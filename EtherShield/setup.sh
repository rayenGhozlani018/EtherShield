#!/usr/bin/env bash
# Prépare le laboratoire. À lancer UNE fois, dans un GitHub Codespace :
# tout s'installe sur la machine cloud, rien sur votre PC.
set -euo pipefail
cd "$(dirname "$0")"

echo "1/4 Foundry (forge, anvil, cast)"
npm install -g --no-fund --no-audit \
  @foundry-rs/forge-linux-amd64@1.7.1 \
  @foundry-rs/anvil-linux-amd64@1.7.1 \
  @foundry-rs/cast-linux-amd64@1.7.1

echo "2/4 Slither"
pip install --quiet slither-analyzer==0.11.6 || pip install --quiet --break-system-packages slither-analyzer==0.11.6

echo "3/4 Librairies Solidity (versions fixées)"
librairie() { # librairie <dossier> <version> <adresse>
  [ -d "lib/$1" ] || git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$2" "$3" "lib/$1"
}
librairie forge-std v1.16.2 https://github.com/foundry-rs/forge-std
librairie openzeppelin-contracts v5.6.1 https://github.com/OpenZeppelin/openzeppelin-contracts

echo "4/4 Compilation et tests"
forge test

chmod +x demo.sh audit.sh
echo
echo "Tout est prêt. Lancez maintenant : ./demo.sh"
