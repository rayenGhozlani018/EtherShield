// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VaultSecure} from "../src/secure/VaultSecure.sol";
import {TokenSecure} from "../src/secure/TokenSecure.sol";
import {ChequeSecure} from "../src/secure/ChequeSecure.sol";
import {PuzzleSecure} from "../src/secure/PuzzleSecure.sol";
import {AuctionSecure} from "../src/secure/AuctionSecure.sol";

contract FuzzTest is Test {
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function testFuzz_Vault_RetraitEgalDepot(uint96 montant) public {
        vm.assume(montant > 0);
        VaultSecure vault = new VaultSecure();
        vm.deal(alice, montant);

        vm.startPrank(alice);
        vault.deposit{value: montant}();
        vault.withdraw();
        vm.stopPrank();

        assertEq(alice.balance, montant);
        assertEq(address(vault).balance, 0);
    }

    function testFuzz_Token_SansRoleToujoursRefuse(address inconnu, uint256 montant) public {
        address minter = makeAddr("minter");
        vm.assume(inconnu != minter);
        TokenSecure token = new TokenSecure(type(uint256).max, makeAddr("admin"), minter);

        vm.expectRevert();
        vm.prank(inconnu);
        token.mint(inconnu, montant);
        assertEq(token.totalSupply(), 0);
    }

    function testFuzz_Cheque_MontantFalsifieRefuse(uint256 vraiMontant, uint256 fauxMontant) public {
        vm.assume(vraiMontant != fauxMontant);
        (address proprietaire, uint256 cle) = makeAddrAndKey("proprietaire");
        vm.prank(proprietaire);
        ChequeSecure cheque = new ChequeSecure();
        uint256 limite = block.timestamp + 1 days;

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(cle, cheque.hashCheque(bob, vraiMontant, 1, limite));

        vm.expectRevert("Signature invalide");
        cheque.cash(payable(bob), fauxMontant, 1, limite, abi.encodePacked(r, s, v));
    }

    function testFuzz_Puzzle_EnveloppePersonnelle(address copieur, bytes32 sel) public {
        vm.assume(copieur != alice);
        PuzzleSecure puzzle = new PuzzleSecure(keccak256("satoshi"), 1 hours);

        bytes32 enveloppe = puzzle.computeCommitment(alice, "satoshi", sel);
        vm.prank(copieur);
        puzzle.commit(enveloppe);
        vm.warp(puzzle.commitEnd());

        vm.expectRevert("Enveloppe invalide");
        vm.prank(copieur);
        puzzle.reveal("satoshi", sel);
    }

    function testFuzz_Auction_PerdantToujoursRembourse(uint96 offre1, uint96 offre2) public {
        vm.assume(offre1 > 0 && offre2 > offre1);
        AuctionSecure auction = new AuctionSecure();
        vm.deal(alice, offre1);
        vm.deal(bob, offre2);

        vm.prank(alice);
        auction.bid{value: offre1}();
        vm.prank(bob);
        auction.bid{value: offre2}();
        vm.prank(alice);
        auction.withdraw();

        assertEq(alice.balance, offre1);
        assertEq(address(auction).balance, offre2);
    }
}
