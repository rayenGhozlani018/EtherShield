#!/usr/bin/env bash
# A lancer UNE fois dans le Codespace. Rien ne s'installe sur votre PC.
set -euo pipefail
cd "$(dirname "$0")"
echo "1/3 Foundry (forge, cast)"
npm install -g --no-fund --no-audit @foundry-rs/forge-linux-amd64@1.7.1 @foundry-rs/cast-linux-amd64@1.7.1 @foundry-rs/anvil-linux-amd64@1.7.1
echo "2/3 Librairies Solidity"
mkdir -p lib
[ -d lib/forge-std ] || git -c advice.detachedHead=false clone --quiet --depth 1 --branch v1.16.2 https://github.com/foundry-rs/forge-std lib/forge-std
[ -d lib/openzeppelin-contracts ] || git -c advice.detachedHead=false clone --quiet --depth 1 --branch v5.6.1 https://github.com/OpenZeppelin/openzeppelin-contracts lib/openzeppelin-contracts
echo "3/3 Compilation et tests"
forge test
echo
echo "Tout est pret. Lancez une attaque, par exemple : forge test --match-test Reentrancy -vv"
