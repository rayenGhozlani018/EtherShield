// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {AuctionVulnerable} from "../src/vulnerable/AuctionVulnerable.sol";
import {AuctionSecure} from "../src/secure/AuctionSecure.sol";
import {DosAttacker, IAuction} from "../src/attack/DosAttacker.sol";

contract DenialOfServiceTest is Test {
    AuctionVulnerable vulnerable;
    AuctionSecure secure;
    DosAttacker attaque;

    address vendeur = makeAddr("vendeur");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address mallory = makeAddr("mallory");

    function setUp() public {
        vm.startPrank(vendeur);
        vulnerable = new AuctionVulnerable();
        secure = new AuctionSecure();
        vm.stopPrank();

        attaque = new DosAttacker();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(mallory, 1 ether);
    }

    function test_Avant_EnchereBloquee() public {
        vm.prank(mallory);
        attaque.attack{value: 1 ether}(IAuction(address(vulnerable)));

        vm.expectRevert("Remboursement echoue");
        vm.prank(bob);
        vulnerable.bid{value: 5 ether}();

        vm.prank(vendeur);
        vulnerable.close();
        emit log_named_decimal_uint("Offre refusee de Bob     ", 5 ether, 18);
        emit log_named_decimal_uint("Ce que touche le vendeur ", vendeur.balance, 18);
        assertEq(vulnerable.highestBidder(), address(attaque));
        assertEq(vendeur.balance, 1 ether);
    }

    function test_Apres_EnchereContinue() public {
        vm.prank(mallory);
        attaque.attack{value: 1 ether}(IAuction(address(secure)));

        vm.prank(bob);
        secure.bid{value: 5 ether}();

        vm.prank(vendeur);
        secure.close();
        assertEq(secure.highestBidder(), bob);
        assertEq(vendeur.balance, 5 ether);
    }

    function test_Apres_PerdantRecupereSaMise() public {
        vm.prank(alice);
        secure.bid{value: 2 ether}();
        vm.prank(bob);
        secure.bid{value: 3 ether}();
        vm.prank(vendeur);
        secure.close();

        vm.prank(alice);
        secure.withdraw();
        assertEq(alice.balance, 10 ether);

        vm.expectRevert("Rien a retirer");
        vm.prank(alice);
        secure.withdraw();
    }
}
