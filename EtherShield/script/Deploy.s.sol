// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {VaultVulnerable} from "../src/vulnerable/VaultVulnerable.sol";
import {TokenVulnerable} from "../src/vulnerable/TokenVulnerable.sol";
import {WalletVulnerable} from "../src/vulnerable/WalletVulnerable.sol";
import {ChequeVulnerable} from "../src/vulnerable/ChequeVulnerable.sol";
import {PuzzleVulnerable} from "../src/vulnerable/PuzzleVulnerable.sol";
import {AuctionVulnerable} from "../src/vulnerable/AuctionVulnerable.sol";
import {VaultSecure} from "../src/secure/VaultSecure.sol";
import {TokenSecure} from "../src/secure/TokenSecure.sol";
import {WalletSecure} from "../src/secure/WalletSecure.sol";
import {ChequeSecure} from "../src/secure/ChequeSecure.sol";
import {PuzzleSecure} from "../src/secure/PuzzleSecure.sol";
import {AuctionSecure} from "../src/secure/AuctionSecure.sol";

contract Deploy is Script {
    string constant FICHIER = "deployments/anvil.env";

    function run() external {
        require(block.chainid == 31337, "Laboratoire local uniquement (Anvil)");

        vm.createDir("deployments", true);
        vm.writeFile(FICHIER, "# Adresses du dernier deploiement local\n");

        bytes32 reponse = keccak256("satoshi");

        vm.startBroadcast();
        _noter("VAULT_VULNERABLE", address(new VaultVulnerable()));
        _noter("VAULT_SECURE", address(new VaultSecure()));
        _noter("TOKEN_VULNERABLE", address(new TokenVulnerable(1_000 ether)));
        _noter("TOKEN_SECURE", address(new TokenSecure(1_000 ether, msg.sender, msg.sender)));
        _noter("WALLET_VULNERABLE", address(new WalletVulnerable{value: 5 ether}()));
        _noter("WALLET_SECURE", address(new WalletSecure{value: 5 ether}()));
        _noter("CHEQUE_VULNERABLE", address(new ChequeVulnerable{value: 10 ether}()));
        _noter("CHEQUE_SECURE", address(new ChequeSecure{value: 10 ether}()));
        _noter("PUZZLE_VULNERABLE", address(new PuzzleVulnerable{value: 10 ether}(reponse)));
        _noter("PUZZLE_SECURE", address(new PuzzleSecure{value: 10 ether}(reponse, 1 hours)));
        _noter("AUCTION_VULNERABLE", address(new AuctionVulnerable()));
        _noter("AUCTION_SECURE", address(new AuctionSecure()));
        vm.stopBroadcast();
    }

    function _noter(string memory nom, address adresse) private {
        console.log(nom, adresse);
        vm.writeLine(FICHIER, string.concat(nom, "=", vm.toString(adresse)));
    }
}
