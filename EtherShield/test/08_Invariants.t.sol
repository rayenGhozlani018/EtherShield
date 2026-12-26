// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VaultSecure} from "../src/secure/VaultSecure.sol";
import {AuctionSecure} from "../src/secure/AuctionSecure.sol";
import {ReentrancyAttacker, IVault} from "../src/attack/ReentrancyAttacker.sol";
import {DosAttacker, IAuction} from "../src/attack/DosAttacker.sol";

contract VaultHandler is Test {
    VaultSecure public vault = new VaultSecure();
    address[3] users = [makeAddr("alice"), makeAddr("bob"), makeAddr("carol")];
    uint256 public attaquesReussies;

    function deposit(uint256 quiSeed, uint96 montant) external {
        address user = users[quiSeed % 3];
        vm.deal(user, montant);
        vm.prank(user);
        vault.deposit{value: montant}();
    }

    function withdraw(uint256 quiSeed) external {
        address user = users[quiSeed % 3];
        if (vault.balances(user) == 0) return;
        vm.prank(user);
        vault.withdraw();
    }

    function attack(uint96 montant) external {
        ReentrancyAttacker attaquant = new ReentrancyAttacker(IVault(address(vault)));
        vm.deal(address(this), montant);
        try attaquant.attack{value: montant}() {
            if (address(attaquant).balance > montant) attaquesReussies++;
        } catch {}
    }

    function sommeDesDepots() external view returns (uint256 total) {
        for (uint256 i = 0; i < 3; i++) {
            total += vault.balances(users[i]);
        }
    }
}

contract AuctionHandler is Test {
    AuctionSecure public auction = new AuctionSecure();
    address[] public participants = [makeAddr("alice"), makeAddr("bob"), makeAddr("carol")];

    function bid(uint256 quiSeed, uint96 supplement) external {
        uint256 offre = auction.highestBid() + supplement + 1;
        address user = participants[quiSeed % 3];
        vm.deal(user, offre);
        vm.prank(user);
        auction.bid{value: offre}();
    }

    function bidPiege(uint96 supplement) external {
        uint256 offre = auction.highestBid() + supplement + 1;
        DosAttacker attaquant = new DosAttacker();
        participants.push(address(attaquant));
        vm.deal(address(this), offre);
        attaquant.attack{value: offre}(IAuction(address(auction)));
    }

    function withdraw(uint256 quiSeed) external {
        address user = participants[quiSeed % 3];
        if (auction.pendingReturns(user) == 0) return;
        vm.prank(user);
        auction.withdraw();
    }

    function sommeDesDettes() external view returns (uint256 total) {
        for (uint256 i = 0; i < participants.length; i++) {
            total += auction.pendingReturns(participants[i]);
        }
    }
}

contract InvariantsTest is Test {
    VaultHandler vaultHandler;
    AuctionHandler auctionHandler;

    function setUp() public {
        vaultHandler = new VaultHandler();
        auctionHandler = new AuctionHandler();
        targetContract(address(vaultHandler));
        targetContract(address(auctionHandler));
    }

    function invariant_Vault_ToujoursSolvable() public view {
        assertEq(address(vaultHandler.vault()).balance, vaultHandler.sommeDesDepots());
        assertEq(vaultHandler.attaquesReussies(), 0);
    }

    function invariant_Auction_ToujoursSolvable() public view {
        AuctionSecure auction = auctionHandler.auction();
        assertEq(address(auction).balance, auction.highestBid() + auctionHandler.sommeDesDettes());
    }
}
