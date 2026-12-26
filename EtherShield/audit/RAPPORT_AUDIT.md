# EtherShield - Rapport d’audit de sécurité

25 décembre 2026

## Synthèse

Les six failles du cahier des charges sont reproduites, corrigées et validées. Les 37 tests automatiques passent, et la même attaque qui réussit sur la version vulnérable échoue sur la version corrigée.

| Réf. | Faille | Contrat | Sévérité | Dégât démontré | Correction |
| --- | --- | --- | --- | --- | --- |
| F-01 | Reentrancy | Vault | Critique | 1 ETH investi, 11 ETH récupérés | Checks-Effects-Interactions et ReentrancyGuard |
| F-02 | Contrôle d’accès | Token | Critique | 1 000 000 de tokens créés pour un plafond de 1 000 | Rôles AccessControl |
| F-03 | tx.origin | Wallet | Élevée | 5 ETH volés par un faux airdrop | Vérification de msg.sender |
| F-04 | Rejeu de signature | Cheque | Élevée | Un chèque de 1 ETH encaissé dix fois | Nonce, expiration et domaine EIP-712 |
| F-05 | Front-running | Puzzle | Moyenne | 10 ETH gagnés en copiant la réponse d’Alice | Commit-reveal en deux phases |
| F-06 | Déni de service | Auction | Moyenne | Enchère bloquée à 1 ETH, offre de 5 ETH refusée | Remboursement par retrait |

La sévérité croise l’impact et la facilité de l’attaque :

- **Critique** : tout est perdu, et n’importe qui peut attaquer sans condition.
- **Élevée** : tout est perdu, mais il faut une action de la victime ou un chèque déjà signé.
- **Moyenne** : le service ou un gain est détourné, sans perte de l’argent déposé.

## Périmètre et méthode

L’audit porte sur 12 contrats : six versions vulnérables et leurs six versions corrigées. Tout s’exécute en local, avec des comptes et des fonds fictifs : les tests dans l’EVM intégrée à Forge, la démonstration sur un réseau Anvil. Le script de déploiement refuse tout autre réseau.

```mermaid
flowchart TD
    T["37 tests Forge et demo.sh"] --> A
    subgraph R["Réseau Ethereum local : Anvil et EVM de test Forge"]
        A["3 contrats d'attaque"] -->|"l'attaque réussit"| V["6 contrats vulnérables"]
        A -->|"l'attaque échoue"| S["6 contrats corrigés"]
    end
    R -->|"code source"| L["Slither"]
    R -->|"résultats des tests"| P["Rapport d'audit"]
    L -->|"29 alertes"| P
```

Chaque faille suit le même parcours :

1. Lire le code à la main et lancer Slither.
2. Prouver la faille avec un test où l’attaque réussit.
3. Corriger le contrat.
4. Relancer la même attaque, puis vérifier que l’usage normal marche toujours.

| Outil | Version | Rôle |
| --- | --- | --- |
| Foundry (Forge, Anvil, Cast) | 1.7.1 | Tests, réseau local, transactions |
| Solidity | 0.8.30 | Compilateur |
| OpenZeppelin Contracts | 5.6.1 | ReentrancyGuard, AccessControl, EIP712, ECDSA |
| Slither | 0.11.6 | Analyse statique |
| forge-std | 1.16.2 | Bibliothèque de tests |

Les librairies externes et les trois contrats d’attaque sont hors périmètre. Les contrats d’attaque servent seulement aux démonstrations.

## F-01 Reentrancy (Vault)

Avec 1 ETH de mise, un attaquant vide tout le vault. Sévérité critique.

**Cause racine.** `withdraw()` envoie l’ETH avant de remettre le solde à zéro. Si le destinataire est un contrat, sa fonction `receive()` s’exécute pendant l’envoi et rappelle `withdraw()`. Le solde n’a pas encore changé, donc le vault paie encore une fois.

**Impact.** Tous les dépôts de tous les clients sont perdus.

**Preuve.** `test_Avant_AttaquantVideLeVault` : le vault passe de 10 à 0 ETH et le contrat d’attaque finit avec 11 ETH. Dans ses comptes, le vault doit pourtant toujours 10 ETH à Alice.

**Correctif.** Le solde passe à zéro avant l’envoi (ordre Checks-Effects-Interactions). Le verrou `nonReentrant` d’OpenZeppelin ajoute une seconde barrière.

```solidity
// Avant
(bool ok,) = msg.sender.call{value: amount}("");
require(ok, "Transfert echoue");
balances[msg.sender] = 0;

// Après, dans withdraw() external nonReentrant
balances[msg.sender] = 0;
(bool ok,) = msg.sender.call{value: amount}("");
require(ok, "Transfert echoue");
```

**Validation.** `test_Apres_MemeAttaqueBloquee` : la même attaque est annulée et les 10 ETH restent en place. `test_Apres_RetraitNormalMarche` : une cliente normale retire toujours son argent. Chaque barrière suffit seule : l’attaque échoue encore si on enlève l’une des deux.

## F-02 Contrôle d’accès (Token)

N’importe quelle adresse peut se nommer minter et créer autant de tokens qu’elle veut. Sévérité critique.

**Cause racine.** `setMinter()` et `setMaxSupply()` ne vérifient pas qui appelle. Le contrôle dans `mint()` ne protège donc rien, car l’attaquant change d’abord le minter.

**Impact.** La création devient illimitée et les tokens existants perdent leur valeur. Le vrai minter perd aussi son droit.

**Preuve.** `test_Avant_NimporteQuiCreeDesTokens` : trois appels suffisent pour créer 1 000 000 de tokens, alors que le plafond était de 1 000.

**Correctif.** Deux rôles séparés avec `AccessControl` d’OpenZeppelin. `DEFAULT_ADMIN_ROLE` règle le plafond et distribue les rôles. `MINTER_ROLE` crée des tokens, et rien d’autre. `setMinter()` est supprimée.

```solidity
// Avant
function setMaxSupply(uint256 newMaxSupply) external {

// Après
function setMaxSupply(uint256 newMaxSupply) external onlyRole(DEFAULT_ADMIN_ROLE) {
```

**Validation.** `test_Apres_AttaquantSansRoleRefuse` : les trois appels sont refusés. `test_Apres_ChaqueRoleASaMission` : le minter crée des tokens mais ne peut pas changer le plafond. Le fuzzing essaie 500 adresses au hasard, toutes refusées.

## F-03 tx.origin (Wallet)

Il suffit que la propriétaire appelle un contrat piégé pour que son wallet soit vidé. Sévérité élevée.

**Cause racine.** `tx.origin` désigne la personne qui a lancé la transaction, pas l’appelant direct. Alice appelle un faux airdrop, qui appelle à son tour le wallet. Pour le wallet, `tx.origin` vaut toujours Alice, donc il accepte.

**Impact.** Tout le contenu du wallet part en une seule transaction, sans vol de clé privée.

**Preuve.** `test_Avant_FauxAirdropVideLeWallet` : le wallet passe de 5 à 0 ETH et l’attaquante reçoit 5 ETH.

**Correctif.** Vérifier l’appelant direct.

```solidity
// Avant
require(tx.origin == owner, "Pas le proprietaire");

// Après
require(msg.sender == owner, "Pas le proprietaire");
```

**Validation.** `test_Apres_FauxAirdropBloque` : le wallet voit que l’appelant est le piège et refuse. `test_Apres_ProprietairePeutPayer` : Alice peut toujours payer elle-même.

## F-04 Rejeu de signature (Cheque)

Un chèque signé une seule fois peut être encaissé autant de fois qu’on veut. Sévérité élevée.

**Cause racine.** Le message signé contient seulement le destinataire et le montant. Rien n’indique s’il a déjà servi, jusqu’à quand il est valable, ni pour quel contrat.

**Impact.** Le bénéficiaire d’un seul chèque peut vider le contrat. La même signature marche aussi sur un autre contrat d’Alice.

**Preuve.** `test_Avant_UnChequeEncaisseDixFois` : un chèque de 1 ETH rapporte 10 ETH. `test_Avant_ChequeValableSurUnAutreContrat` : la signature est acceptée par un second contrat.

**Correctif.** Le message suit la norme EIP-712 et contient trois éléments de plus.

- **Nonce** : le numéro du chèque, utilisable une seule fois.
- **Expiration** : la date limite d’encaissement.
- **Domaine** : le nom, la version, la chaîne et l’adresse du contrat.

```solidity
require(block.timestamp <= deadline, "Cheque expire");
require(!usedNonces[nonce], "Cheque deja encaisse");
require(ECDSA.recover(digest, signature) == owner, "Signature invalide");
usedNonces[nonce] = true;
```

**Validation.** Cinq tests vérifient que le chèque est refusé une deuxième fois, avec un numéro modifié, après la date limite, sur un autre contrat et sur une autre chaîne. Le fuzzing modifie le montant 500 fois, et la signature est toujours refusée.

## F-05 Front-running (Puzzle)

Celle qui trouve la réponse peut perdre contre celle qui la copie. Sévérité moyenne.

**Cause racine.** La réponse est envoyée en clair. Avant d’entrer dans un bloc, la transaction attend dans le mempool, où tout le monde peut la lire. Une copieuse paie plus de gas et passe devant.

**Impact.** La récompense va à la mauvaise personne. La vraie gagnante paie même le gas d’une transaction échouée.

**Preuve.** Sur Anvil, avec `./demo.sh mempool` :

| Joueuse | Gas proposé | Place dans le bloc | Résultat |
| --- | --- | --- | --- |
| Alice, qui a trouvé | 2 gwei | 2 | Transaction échouée |
| Mallory, qui a copié | 50 gwei | 1 | Gagne 10 ETH |

Le test `test_Avant_CopieurPasseDevant` reproduit le même ordre.

**Correctif.** Commit-reveal en deux phases qui ne se chevauchent pas. Pendant la première heure, chacun dépose une enveloppe fermée, c’est-à-dire un hash de son adresse, de sa réponse et d’un sel secret. Ensuite les dépôts sont fermés et chacun révèle sa réponse.

```solidity
// Phase 1
require(block.timestamp < commitEnd, "Phase commit terminee");
commitments[msg.sender] = commitment;

// Phase 2
require(block.timestamp >= commitEnd, "Phase reveal pas ouverte");
require(commitments[msg.sender] == computeCommitment(msg.sender, answer, salt), "Enveloppe invalide");
```

**Validation.** Sur Anvil, Mallory copie encore la réponse et passe encore en premier, mais sa transaction échoue et Alice gagne. Trois tests vérifient qu’on ne peut ni déposer trop tard, ni copier l’enveloppe d’une autre, ni révéler trop tôt.

## F-06 Déni de service (Auction)

Un participant qui refuse d’être remboursé bloque toute l’enchère. Sévérité moyenne.

**Cause racine.** `bid()` rembourse l’ancien meneur avant d’accepter la nouvelle offre. Si ce meneur est un contrat sans fonction `receive()`, le remboursement échoue et annule toute la transaction.

**Impact.** Plus personne ne peut surenchérir. L’attaquant gagne au prix qu’il a choisi et le vendeur perd la différence.

**Preuve.** `test_Avant_EnchereBloquee` : l’attaquant mène à 1 ETH, l’offre de 5 ETH de Bob est refusée, et le vendeur touche seulement 1 ETH.

**Correctif.** Remplacer l’envoi automatique (push) par un retrait (pull). Le contrat note ce qu’il doit, et chaque perdant vient chercher son argent.

```solidity
// Avant, dans bid()
(bool ok,) = previousBidder.call{value: previousBid}("");
require(ok, "Remboursement echoue");

// Après, dans bid() : aucun appel externe
pendingReturns[highestBidder] += highestBid;
```

**Validation.** `test_Apres_EnchereContinue` : Bob passe devant le même attaquant et le vendeur touche 5 ETH. `test_Apres_PerdantRecupereSaMise` : un perdant honnête récupère toute sa mise, une seule fois.

## Analyse Slither

Slither donne 29 alertes et ne trouve directement que deux des six failles, F-01 et F-03. Après correction, aucune alerte confirmée ne reste.

| Détecteur | Impact selon Slither | Contrat | Avant | Après | Verdict |
| --- | --- | --- | --- | --- | --- |
| `reentrancy-eth` | High | Vault | 1 | 0 | Confirmé : F-01 |
| `reentrancy-events` | Low | Vault | 1 | 0 | Confirmé : même cause que F-01 |
| `tx-origin` | Medium | Wallet | 1 | 0 | Confirmé : F-03 |
| `arbitrary-send-eth` | High | Wallet | 1 | 0 | Confirmé : conséquence de F-03 |
| `missing-zero-check` | Low | Token | 1 | 0 | Confirmé mais mineur : `setMinter()` acceptait l’adresse zéro |
| `arbitrary-send-eth` | High | Cheque | 1 | 1 | Faux positif : la destination est signée par la propriétaire |
| `arbitrary-send-eth` | High | Puzzle | 1 | 0 | Faux positif : payer le gagnant est le but du contrat |
| `erc20-interface` | Medium | Wallet | 1 | 1 | Faux positif : Slither prend le wallet pour un token, à cause du nom `transfer` |
| `missing-zero-check` | Low | Cheque, Wallet | 2 | 2 | Accepté : la propriétaire choisit la destination |
| `timestamp` | Low | Cheque, Puzzle | 0 | 3 | Accepté : quelques secondes d’écart ne changent rien à une limite d’une heure ou d’un jour |
| `low-level-calls` | Info | Tous sauf Token | 6 | 6 | Accepté : `call` est voulu et chaque retour est vérifié |
| **Total** |  |  | **16** | **13** |  |

Slither n’a pas vu F-02, F-04, F-05 et F-06. Ces failles dépendent du sens du contrat : qui a le droit de changer le minter, ce qu’une signature doit contenir, ce que l’ordre des transactions change. Un outil automatique ne connaît pas ces règles, d’où l’importance de la lecture manuelle et des tests.

## Validation

Les 37 tests passent, dont 7 attaques réussies avant correction et 16 contrôles après correction.

| Type de test | Nombre | Ce qu’il prouve |
| --- | --- | --- |
| Fondamentaux Ethereum | 7 | Storage, gas, événements, payable, échec atomique, signatures |
| Avant correction | 7 | L’attaque réussit sur la version vulnérable |
| Après correction | 16 | La même attaque échoue et l’usage normal marche toujours |
| Fuzzing | 5 | La règle tient pour 500 valeurs au hasard par test |
| Invariants | 2 | La règle tient après 5 000 actions au hasard, attaques comprises |

Les deux invariants portent sur l’argent. Le vault possède toujours exactement ce qu’il doit à ses clients. L’enchère possède toujours l’offre gagnante plus les remboursements dus.

Les tests eux-mêmes ont été vérifiés en abîmant les corrections de 15 façons différentes. Dans 13 cas, au moins un test échoue. Par exemple, sans la ligne `usedNonces[nonce] = true`, le test `test_Apres_DeuxiemeEncaissementRefuse` échoue. Les 2 autres cas enlèvent une seule des deux barrières du vault, et l’autre suffit à bloquer l’attaque.

## Limites résiduelles

Les corrections bloquent les six attaques étudiées, mais ne rendent pas ces contrats prêts pour un réseau public.

| Réf. | Ce qui reste possible | Piste d’amélioration |
| --- | --- | --- |
| F-01 | La protection couvre seulement `withdraw()`. Une nouvelle fonction écrite dans le mauvais ordre rouvrirait la faille | Relancer Slither et les invariants à chaque changement |
| F-02 | Si la clé de l’admin est volée, tout le token est compromis | Confier le rôle admin à un multisig avec délai |
| F-03 | Le wallet dépend d’une seule clé | Exiger plusieurs signatures |
| F-04 | Alice ne peut pas annuler un chèque signé avant sa date limite | Ajouter une fonction d’annulation du nonce |
| F-05 | Si deux joueurs ont la bonne réponse, l’ordre compte encore. Si personne ne trouve, la récompense reste bloquée | Partager le gain et prévoir un remboursement |
| F-06 | Le perdant doit payer une transaction pour récupérer sa mise | Accepter ce coût, ou l’afficher clairement |

Les tests, le fuzzing et Slither réduisent le risque mais ne prouvent pas l’absence de toute faille. Une vérification formelle et un audit externe seraient nécessaires avant un vrai déploiement.

## Reproduire les résultats

Tout s’exécute dans un GitHub Codespace, depuis le navigateur. Aucun outil n’est installé sur le PC.

1. Ouvrir le dépôt sur GitHub, puis **Code**, **Codespaces**, **Create codespace**.
2. Dans le terminal, lancer `bash setup.sh` une seule fois.
3. Lancer les commandes ci-dessous.

| Commande | Résultat |
| --- | --- |
| `forge test` | Les 37 tests |
| `forge test --match-test Avant -vv` | Les attaques qui réussissent, avec les montants |
| `forge test --match-test Apres` | Les mêmes attaques bloquées |
| `./demo.sh` | La démonstration finale sur Anvil, étape par étape |
| `./demo.sh mempool` | Le front-running dans un vrai mempool |
| `./audit.sh` | L’analyse Slither avant et après correction |

Résultats bruts : [tests](tests.txt), [Slither avant correction](slither-vulnerable.txt), [Slither après correction](slither-secure.txt).
