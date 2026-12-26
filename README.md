# EtherBank

Une banque de laboratoire écrite en Solidity, **volontairement vulnérable**.
Elle contient **4 failles** classiques. Pour chaque faille : une attaque qui
réussit sur la banque vulnérable, puis la même attaque **bloquée** sur la banque
corrigée.

Tout tourne en local avec des fonds fictifs. Rien n'est déployé sur un réseau public.

## Les fichiers

```
src/VulnerableBank.sol   la banque avec les 4 failles
src/SecureBank.sol       la même banque, corrigée
src/Attackers.sol        les contrats d'attaque
test/Bank.t.sol          les 4 attaques automatiques (avant / après)
```

## Lancer (dans un GitHub Codespace, rien à installer sur le PC)

```bash
bash setup.sh      # une seule fois : installe Foundry + les librairies
```

## Les 4 attaques — une commande chacune

Chaque commande lance l'attaque toute seule et affiche ce qui se passe.
`_Avant` = sur la banque vulnérable (l'attaque réussit).
`_Apres` = sur la banque corrigée (l'attaque échoue).

| Commande | Ce qu'elle montre |
| --- | --- |
| `forge test --match-test Reentrancy -vv` | Vault vidé : 1 ETH de mise → 11 ETH volés, puis attaque bloquée |
| `forge test --match-test AccessControl -vv` | N'importe qui devient gérant et vide la banque, puis bloqué |
| `forge test --match-test TxOrigin -vv` | Un faux cadeau vide la banque du gérant, puis bloqué |
| `forge test --match-test Dos -vv` | Un client bloque la distribution pour tous, puis contourné |

Tout lancer d'un coup : `forge test -vv`.

---

## Les 4 failles en détail

### 1. Reentrancy — `withdraw()`

**Le problème.** La banque envoie l'ETH **avant** de remettre le solde à zéro.
Un contrat qui reçoit l'ETH peut rappeler `withdraw()` aussitôt : son solde n'a
pas encore changé, donc la banque le paie encore, en boucle.

**La correction.** Mettre le solde à zéro **avant** l'envoi (ordre
Checks-Effects-Interactions), plus le verrou `nonReentrant` d'OpenZeppelin.

```solidity
// Avant : balances[msg.sender] = 0 ;  APRÈS le call  (trop tard)
// Après : balances[msg.sender] = 0 ;  AVANT le call  + nonReentrant
```

### 2. Access control — `setOwner()`

**Le problème.** `setOwner()` ne vérifie pas qui appelle : n'importe qui se
nomme gérant, puis vide la banque avec `collectAll()`.

**La correction.** `setOwner()` devient `onlyOwner` : seul le gérant actuel peut
transmettre le rôle.

### 3. tx.origin — `payFrom()`

**Le problème.** L'authentification utilise `tx.origin` (la personne qui a lancé
la transaction). Si le gérant clique sur un contrat piégé, ce contrat appelle
`payFrom()` et `tx.origin` vaut toujours le gérant : la banque accepte.

**La correction.** Vérifier `msg.sender` (l'appelant direct). Le piège n'est plus
le gérant, donc il est refusé.

### 4. Déni de service — `distribute()`

**Le problème.** `distribute()` envoie l'ETH à chaque client dans une boucle. Si
un seul client refuse l'ETH, tout l'appel échoue et personne n'est payé.

**La correction.** Ne plus envoyer dans la boucle : on **note** ce qu'on doit, et
chaque client vient retirer son bonus avec `withdrawBonus()` (schéma "pull").

---

## Livrables

- **EtherBank_Rapport.pdf** — rapport d'audit (4 failles : description, sévérité, impact, preuve, correctif, validation).
- **EtherBank_Presentation.pptx** — présentation pour la soutenance (PowerPoint).
- **captures/** — captures d'écran des tests (la preuve de chaque attaque).

## Périmètre de sécurité

Les contrats de `src/VulnerableBank.sol` et `src/Attackers.sol` servent
uniquement à l'apprentissage, sur un réseau local. Ne jamais les déployer sur un
réseau public.
