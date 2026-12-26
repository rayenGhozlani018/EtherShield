# EtherShield

Laboratoire de sécurité Ethereum : six failles classiques des smart contracts, reproduites sur un réseau local, puis corrigées et testées.

Chaque faille existe en deux versions. La même attaque réussit sur la version vulnérable et échoue sur la version corrigée.

## Les six failles

| N° | Faille | L'attaque en une phrase | La correction |
| --- | --- | --- | --- |
| 1 | Reentrancy | Redemander un retrait pendant que le vault envoie encore l'argent | Solde à zéro avant l'envoi, plus un verrou |
| 2 | Contrôle d'accès | Se nommer minter soi-même et créer des tokens | Rôles admin et minter séparés |
| 3 | tx.origin | Faire cliquer la propriétaire sur un faux cadeau | Vérifier `msg.sender` |
| 4 | Rejeu de signature | Encaisser dix fois le même chèque signé | Numéro unique, date limite, domaine EIP-712 |
| 5 | Front-running | Copier la bonne réponse dans le mempool et payer plus de gas | Enveloppe fermée, puis révélation (commit-reveal) |
| 6 | Déni de service | Refuser le remboursement pour bloquer l'enchère | Chacun vient retirer son argent |

Le détail (cause, impact, preuve, correctif, limites) est dans [audit/RAPPORT_AUDIT.md](audit/RAPPORT_AUDIT.md).

## Démarrer sans rien installer sur le PC

Tout tourne dans un GitHub Codespace, une machine Linux ouverte dans le navigateur.

1. Sur la page du dépôt : **Code** > **Codespaces** > **Create codespace on main**.
2. Dans le terminal qui s'ouvre en bas :

```bash
bash setup.sh   # une seule fois : installe Foundry et Slither, puis lance les tests
./demo.sh       # démonstration guidée
```

## Voir une faille dans Remix, sans compte

Exemple avec la faille 2 (contrôle d'accès), sur la « Remix VM », une blockchain simulée dans le navigateur.

1. Ouvrir <https://remix.ethereum.org> et créer deux fichiers dans `contracts/` : `TokenVulnerable.sol` et `TokenSecure.sol`, avec le code de `src/`.
2. Compiler avec Ctrl+S, puis ouvrir l'onglet **Deploy** et garder l'environnement **Remix VM**.
3. Avec le compte 1, déployer `TokenVulnerable` avec `_maxSupply = 1000`.
4. Avec le compte 2 (l'attaquant), appeler `setMinter(compte 2)`, `setMaxSupply(1000000)` puis `mint(compte 2, 1000000)`. Les trois appels passent et `balanceOf(compte 2)` vaut 1000000.
5. Avec le compte 1, déployer `TokenSecure` avec `1000`, `compte 1`, `compte 1`. Refaire l'attaque avec le compte 2 : `grantRole`, `setMaxSupply` et `mint` sont refusés avec `AccessControlUnauthorizedAccount`.

## Commandes

| Commande | Ce qu'elle fait |
| --- | --- |
| `forge test` | Lance les 37 tests |
| `forge test --match-test Avant -vv` | Montre les attaques qui réussissent, avec les montants |
| `forge test --match-test Apres` | Montre les mêmes attaques bloquées |
| `./demo.sh` | Démonstration finale sur Anvil : déployer, attaquer, expliquer, corriger, retester |
| `./demo.sh mempool` | Front-running dans un vrai mempool local |
| `./audit.sh` | Analyse Slither avant et après correction |

Pour déployer les 12 contrats à la main, lancer `anvil` dans un premier terminal, puis dans un second :

```bash
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast \
  --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
```

Les adresses sont enregistrées dans `deployments/anvil.env`.

## Organisation

```text
src/vulnerable/   6 contrats volontairement vulnérables
src/secure/       les 6 mêmes contrats, corrigés
src/attack/       3 contrats d'attaque de laboratoire
test/             37 tests : bases d'Ethereum, avant/après, fuzzing, invariants
script/           déploiement local
audit/            rapport d'audit, résultats bruts de Slither et des tests
```

## Périmètre de sécurité

- Tout reste sur un réseau local (Anvil, chain id 31337). Le script de déploiement refuse tout autre réseau.
- Aucune clé privée dans le dépôt : Anvil signe avec ses comptes de test publics.
- Les contrats de `src/vulnerable/` et `src/attack/` servent uniquement à l'apprentissage. Ne jamais les déployer sur un réseau public.
