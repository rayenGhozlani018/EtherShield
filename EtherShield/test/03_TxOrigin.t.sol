// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {WalletVulnerable} from "../src/vulnerable/WalletVulnerable.sol";
import {WalletSecure} from "../src/secure/WalletSecure.sol";
import {TxOriginAttacker, IWallet} from "../src/attack/TxOriginAttacker.sol";

contract TxOriginTest is Test {
    WalletVulnerable vulnerable;
    WalletSecure secure;

    address alice = makeAddr("alice");
    address mallory = makeAddr("mallory");

    function setUp() public {
        vm.deal(alice, 10 ether);
        vm.startPrank(alice);
        vulnerable = new WalletVulnerable{value: 5 ether}();
        secure = new WalletSecure{value: 5 ether}();
        vm.stopPrank();
    }

    function test_Avant_FauxAirdropVideLeWallet() public {
        vm.prank(mallory);
        TxOriginAttacker piege = new TxOriginAttacker(IWallet(address(vulnerable)));
        emit log_named_decimal_uint("Wallet d'Alice avant", address(vulnerable).balance, 18);

        vm.prank(alice, alice);
        piege.claimAirdrop();

        emit log_named_decimal_uint("Wallet d'Alice apres", address(vulnerable).balance, 18);
        assertEq(address(vulnerable).balance, 0);
        assertEq(mallory.balance, 5 ether);
    }

    function test_Apres_FauxAirdropBloque() public {
        vm.prank(mallory);
        TxOriginAttacker piege = new TxOriginAttacker(IWallet(address(secure)));

        vm.expectRevert("Pas le proprietaire");
        vm.prank(alice, alice);
        piege.claimAirdrop();

        assertEq(address(secure).balance, 5 ether);
        assertEq(mallory.balance, 0);
    }

    function test_Apres_ProprietairePeutPayer() public {
        address bob = makeAddr("bob");

        vm.prank(alice, alice);
        secure.transfer(payable(bob), 2 ether);

        assertEq(bob.balance, 2 ether);
        assertEq(address(secure).balance, 3 ether);
    }
}
