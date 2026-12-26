// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VaultVulnerable} from "../src/vulnerable/VaultVulnerable.sol";
import {VaultSecure} from "../src/secure/VaultSecure.sol";
import {ReentrancyAttacker, IVault} from "../src/attack/ReentrancyAttacker.sol";

contract ReentrancyTest is Test {
    VaultVulnerable vulnerable;
    VaultSecure secure;

    address alice = makeAddr("alice");
    address mallory = makeAddr("mallory");

    function setUp() public {
        vulnerable = new VaultVulnerable();
        secure = new VaultSecure();

        vm.deal(alice, 20 ether);
        vm.startPrank(alice);
        vulnerable.deposit{value: 10 ether}();
        secure.deposit{value: 10 ether}();
        vm.stopPrank();
        vm.deal(mallory, 1 ether);
    }

    function test_Avant_AttaquantVideLeVault() public {
        ReentrancyAttacker attaque = new ReentrancyAttacker(IVault(address(vulnerable)));
        emit log_named_decimal_uint("Vault avant l'attaque ", address(vulnerable).balance, 18);

        vm.prank(mallory);
        attaque.attack{value: 1 ether}();

        emit log_named_decimal_uint("Vault apres l'attaque ", address(vulnerable).balance, 18);
        emit log_named_decimal_uint("Butin de l'attaquant  ", address(attaque).balance, 18);

        assertEq(address(vulnerable).balance, 0);
        assertEq(address(attaque).balance, 11 ether);

        assertEq(vulnerable.balances(alice), 10 ether);
    }

    function test_Apres_MemeAttaqueBloquee() public {
        ReentrancyAttacker attaque = new ReentrancyAttacker(IVault(address(secure)));

        vm.expectRevert("Transfert echoue");
        vm.prank(mallory);
        attaque.attack{value: 1 ether}();

        assertEq(address(secure).balance, 10 ether);
        assertEq(mallory.balance, 1 ether);
    }

    function test_Apres_RetraitNormalMarche() public {
        vm.prank(alice);
        secure.withdraw();

        assertEq(alice.balance, 10 ether);
        assertEq(secure.balances(alice), 0);
    }
}
