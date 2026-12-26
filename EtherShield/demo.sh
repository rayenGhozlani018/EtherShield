#!/usr/bin/env bash
# Démonstration finale (section 9 du cahier des charges) sur un réseau Anvil local.
#
#   ./demo.sh            démonstration principale : reentrancy
#   ./demo.sh mempool    démonstration bonus : front-running dans un vrai mempool
#   AUTO=1 ./demo.sh     la même chose, sans pause entre les étapes
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"

RPC=http://127.0.0.1:8545
# Comptes de test publics d'Anvil. Le nœud signe pour eux : aucune clé privée dans ce projet.
ADMIN=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
ALICE=0x70997970C51812dc3A010C7d01b50e0d17dc79C8
MALLORY=0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC

# ---------- petites fonctions d'aide ----------
titre() { printf '\n\033[1;36m=== %s ===\033[0m\n' "$1"; }
pause() { [ -n "${AUTO:-}" ] || read -rp $'\n   [Entrée] pour continuer... ' _; }
solde() { cast balance "$1" --ether --rpc-url "$RPC" | sed 's/\.\?0*$//'; }
lire() { cast call "$@" --rpc-url "$RPC"; }

# envoyer <compte> <contrat> <fonction> [arguments...] : envoie une transaction et dit si elle passe
envoyer() {
  local compte=$1; shift
  local sortie
  if sortie=$(cast send --unlocked --from "$compte" --rpc-url "$RPC" "$@" 2>&1); then
    printf '   \033[32mTransaction acceptée\033[0m\n'
  else
    printf '   \033[31mTransaction refusée\033[0m, raison : "%s"\n' "$(grep -oE 'reverted: [^,"]*' <<<"$sortie" | head -1 | sed 's/reverted: //')"
  fi
}

demarrer_reseau() {
  if cast chain-id --rpc-url "$RPC" >/dev/null 2>&1; then
    echo "Un réseau tourne déjà sur le port 8545. Arrêtez-le puis relancez la démo."; exit 1
  fi
  anvil --silent & PID_ANVIL=$!
  trap 'kill $PID_ANVIL 2>/dev/null || true' EXIT
  until cast chain-id --rpc-url "$RPC" >/dev/null 2>&1; do sleep 0.2; done
  forge script script/Deploy.s.sol --rpc-url "$RPC" --broadcast --unlocked --sender "$ADMIN" >/dev/null
  source deployments/anvil.env
  echo "Anvil est lancé (chain id $(cast chain-id --rpc-url "$RPC")) et les 12 contrats sont déployés."
}

# ---------- démonstration principale ----------
demo_reentrancy() {
  titre "1. Réseau local et déploiement"
  demarrer_reseau
  grep VAULT deployments/anvil.env
  pause

  titre "2. Alice, cliente honnête, dépose 10 ETH dans chaque vault"
  envoyer "$ALICE" "$VAULT_VULNERABLE" "deposit()" --value 10ether
  envoyer "$ALICE" "$VAULT_SECURE" "deposit()" --value 10ether
  echo "   Vault vulnérable : $(solde "$VAULT_VULNERABLE") ETH"
  echo "   Vault corrigé    : $(solde "$VAULT_SECURE") ETH"
  pause

  titre "3. Mallory attaque le vault VULNÉRABLE avec 1 ETH"
  local attaque1 attaque2
  attaque1=$(deployer_attaque "$VAULT_VULNERABLE")
  envoyer "$MALLORY" "$attaque1" "attack()" --value 1ether
  echo "   Vault vulnérable       : $(solde "$VAULT_VULNERABLE") ETH"
  echo "   Contrat de l'attaquant : $(solde "$attaque1") ETH"
  pause

  titre "4. La cause : l'ETH part AVANT la mise à jour du solde"
  sed -n '/function withdraw/,/^    }/p' src/vulnerable/VaultVulnerable.sol
  pause

  titre "5. La correction : solde à zéro d'abord, envoi à la fin, plus un verrou"
  sed -n '/function withdraw/,/^    }/p' src/secure/VaultSecure.sol
  pause

  titre "6. La MÊME attaque contre le vault CORRIGÉ"
  attaque2=$(deployer_attaque "$VAULT_SECURE")
  envoyer "$MALLORY" "$attaque2" "attack()" --value 1ether
  echo "   Vault corrigé : $(solde "$VAULT_SECURE") ETH"
  pause

  titre "7. Les tests automatiques"
  forge test --match-path test/01_Reentrancy.t.sol
  pause
  forge test --summary
  pause

  titre "8. Slither sur le vault, avant puis après"
  for version in vulnerable secure; do
    echo "--- src/$version"
    slither . --include-paths "src/$version/Vault" --exclude-informational --disable-color 2>&1 \
      | grep -E '^(Detector|INFO:Slither)' || true
  done
}

deployer_attaque() {
  forge create src/attack/ReentrancyAttacker.sol:ReentrancyAttacker --broadcast --unlocked \
    --from "$MALLORY" --rpc-url "$RPC" --constructor-args "$1" 2>/dev/null | awk '/Deployed to/ {print $3}'
}

# ---------- démonstration bonus ----------
demo_mempool() {
  local sel enveloppe tx_alice tx_mallory copie
  sel=0x$(printf '%064d' 42) # le secret d'Alice, 32 octets

  titre "1. Réseau local et déploiement"
  demarrer_reseau
  pause

  titre "2. Alice envoie la bonne réponse à la devinette VULNÉRABLE"
  cast rpc evm_setAutomine false --rpc-url "$RPC" >/dev/null # les transactions attendent dans le mempool
  tx_alice=$(en_attente "$ALICE" 2gwei "$PUZZLE_VULNERABLE" "solve(string)" "satoshi")
  echo "   Sa transaction attend dans le mempool, avec un gas à 2 gwei."
  pause

  titre "3. Mallory lit le mempool"
  copie=$(cast decode-calldata "solve(string)" "$(cast tx "$tx_alice" input --rpc-url "$RPC")")
  echo "   Réponse d'Alice, visible par tous : $copie"
  tx_mallory=$(en_attente "$MALLORY" 50gwei "$PUZZLE_VULNERABLE" "solve(string)" "${copie//\"/}")
  echo "   Mallory envoie la même réponse, avec un gas à 50 gwei."
  pause

  titre "4. Le bloc est miné : le gas le plus élevé passe en premier"
  miner
  resultat "Alice  " "$tx_alice"
  resultat "Mallory" "$tx_mallory"
  echo "   Gagnant : $(nom "$(lire "$PUZZLE_VULNERABLE" 'winner()(address)')")"
  pause

  titre "5. Version CORRIGÉE, phase 1 : Alice dépose une enveloppe fermée"
  enveloppe=$(lire "$PUZZLE_SECURE" "computeCommitment(address,string,bytes32)(bytes32)" "$ALICE" "satoshi" "$sel")
  en_attente "$ALICE" 2gwei "$PUZZLE_SECURE" "commit(bytes32)" "$enveloppe" >/dev/null
  miner
  echo "   Tout le monde voit seulement : $enveloppe"
  cast rpc evm_increaseTime 3600 --rpc-url "$RPC" >/dev/null
  miner
  echo "   Une heure passe : la phase 1 est fermée."
  pause

  titre "6. Phase 2 : Alice révèle, Mallory copie encore et paie plus de gas"
  tx_alice=$(en_attente "$ALICE" 2gwei "$PUZZLE_SECURE" "reveal(string,bytes32)" "satoshi" "$sel")
  tx_mallory=$(en_attente "$MALLORY" 50gwei "$PUZZLE_SECURE" "reveal(string,bytes32)" "satoshi" "$sel")
  miner
  resultat "Alice  " "$tx_alice"
  resultat "Mallory" "$tx_mallory"
  echo "   Gagnant : $(nom "$(lire "$PUZZLE_SECURE" 'winner()(address)')")"
}

# en_attente <compte> <prix du gas> <contrat> <fonction> [arguments...] : envoie sans attendre le minage
en_attente() {
  local compte=$1 prix=$2; shift 2
  cast send --async --unlocked --from "$compte" --gas-limit 200000 --gas-price "$prix" \
    --priority-gas-price 1gwei --rpc-url "$RPC" "$@"
}
miner() { cast rpc evm_mine --rpc-url "$RPC" >/dev/null; }
resultat() {
  local place statut
  place=$(cast receipt "$2" transactionIndex --rpc-url "$RPC")
  statut=$(cast receipt "$2" status --rpc-url "$RPC")
  printf '   %s : place %s dans le bloc, %s\n' "$1" "$((place + 1))" \
    "$([[ $statut == 1* || $statut == true* ]] && echo 'transaction réussie' || echo 'transaction échouée')"
}
nom() { [ "${1,,}" = "${ALICE,,}" ] && echo "Alice" || { [ "${1,,}" = "${MALLORY,,}" ] && echo "Mallory" || echo "$1"; }; }

case "${1:-}" in
  "") demo_reentrancy ;;
  mempool) demo_mempool ;;
  *) echo "Usage : ./demo.sh [mempool]"; exit 1 ;;
esac
titre "Fin de la démonstration"
