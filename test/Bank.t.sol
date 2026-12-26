// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "forge-std/Test.sol";
import {VulnerableBank} from "../src/VulnerableBank.sol";
import {SecureBank} from "../src/SecureBank.sol";
import {IBank, ReentrancyAttacker, TxOriginAttacker, DosClient} from "../src/Attackers.sol";

contract BankTest is Test {
    address owner = makeAddr("owner"); // le gerant de la banque
    address alice = makeAddr("alice"); // cliente honnete
    address mallory = makeAddr("mallory"); // attaquante

    function _eth(uint256 wei_) internal pure returns (uint256) {
        return wei_ / 1 ether;
    }

    // ========================================================
    // FAILLE 1 — REENTRANCY
    // ========================================================
    function test_Reentrancy_Avant() public {
        VulnerableBank bank = new VulnerableBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        vm.deal(mallory, 1 ether);
        vm.prank(mallory);
        ReentrancyAttacker attaque = new ReentrancyAttacker(IBank(address(bank)));

        console2.log("Banque avant l'attaque (ETH):", _eth(address(bank).balance));
        vm.prank(mallory);
        attaque.attack{value: 1 ether}();
        console2.log("Banque apres l'attaque (ETH):", _eth(address(bank).balance));
        console2.log("Butin de l'attaquant   (ETH):", _eth(address(attaque).balance));

        assertEq(address(bank).balance, 0, "la banque doit etre videe");
        assertEq(address(attaque).balance, 11 ether, "1 ETH de mise -> 11 ETH voles");
    }

    function test_Reentrancy_Apres() public {
        SecureBank bank = new SecureBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        vm.deal(mallory, 1 ether);
        vm.prank(mallory);
        ReentrancyAttacker attaque = new ReentrancyAttacker(IBank(address(bank)));

        vm.prank(mallory);
        vm.expectRevert();
        attaque.attack{value: 1 ether}();

        console2.log("Banque apres l'attaque bloquee (ETH):", _eth(address(bank).balance));
        assertEq(address(bank).balance, 10 ether, "l'argent d'Alice reste intact");
    }

    // ========================================================
    // FAILLE 2 — ACCESS CONTROL
    // ========================================================
    function test_AccessControl_Avant() public {
        vm.prank(owner);
        VulnerableBank bank = new VulnerableBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        console2.log("Owner avant (c'est le gerant):", bank.owner() == owner);
        vm.startPrank(mallory);
        bank.setOwner(mallory); // n'importe qui devient owner
        bank.collectAll(); // puis vide la banque
        vm.stopPrank();

        console2.log("Banque apres l'attaque (ETH):", _eth(address(bank).balance));
        console2.log("Butin de Mallory       (ETH):", _eth(mallory.balance));
        assertEq(bank.owner(), mallory, "Mallory a pris le role owner");
        assertEq(mallory.balance, 10 ether, "Mallory a vide la banque");
    }

    function test_AccessControl_Apres() public {
        vm.prank(owner);
        SecureBank bank = new SecureBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        vm.prank(mallory);
        vm.expectRevert("Pas owner");
        bank.setOwner(mallory);

        console2.log("Owner inchange:", bank.owner() == owner);
        assertEq(bank.owner(), owner, "le role owner n'a pas bouge");
        assertEq(address(bank).balance, 10 ether, "l'argent reste intact");
    }

    // ========================================================
    // FAILLE 3 — TX.ORIGIN
    // ========================================================
    function test_TxOrigin_Avant() public {
        vm.prank(owner);
        VulnerableBank bank = new VulnerableBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        vm.prank(mallory);
        TxOriginAttacker piege = new TxOriginAttacker(IBank(address(bank)));

        console2.log("Banque avant l'attaque (ETH):", _eth(address(bank).balance));
        // le gerant est amene a cliquer : msg.sender ET tx.origin = owner
        vm.prank(owner, owner);
        piege.claimReward();
        console2.log("Banque apres l'attaque (ETH):", _eth(address(bank).balance));
        console2.log("Butin de Mallory       (ETH):", _eth(mallory.balance));

        assertEq(address(bank).balance, 0, "la banque est videe");
        assertEq(mallory.balance, 10 ether, "Mallory a tout recupere");
    }

    function test_TxOrigin_Apres() public {
        vm.prank(owner);
        SecureBank bank = new SecureBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        vm.prank(mallory);
        TxOriginAttacker piege = new TxOriginAttacker(IBank(address(bank)));

        vm.prank(owner, owner);
        vm.expectRevert("Pas owner");
        piege.claimReward();

        console2.log("Banque apres l'attaque bloquee (ETH):", _eth(address(bank).balance));
        assertEq(address(bank).balance, 10 ether, "l'argent reste intact");
    }

    // ========================================================
    // FAILLE 4 — DENIAL OF SERVICE
    // ========================================================
    function test_Dos_Avant() public {
        vm.prank(owner);
        VulnerableBank bank = new VulnerableBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        // le client malveillant rejoint la banque (il refuse l'ETH)
        DosClient mechant = new DosClient(IBank(address(bank)));
        vm.deal(address(mechant), 1 ether);
        mechant.joinBank{value: 1 ether}();

        // le gerant veut distribuer un bonus : tout echoue a cause du mechant
        vm.deal(owner, 4 ether);
        vm.prank(owner);
        vm.expectRevert("Echec distribution");
        bank.distribute{value: 4 ether}();

        console2.log("Distribution bloquee : Alice ne recoit rien.");
        assertEq(alice.balance, 0, "la cliente honnete est bloquee");
    }

    function test_Dos_Apres() public {
        vm.prank(owner);
        SecureBank bank = new SecureBank();
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        bank.deposit{value: 10 ether}();

        DosClient mechant = new DosClient(IBank(address(bank)));
        vm.deal(address(mechant), 1 ether);
        mechant.joinBank{value: 1 ether}();

        // la distribution note seulement : elle reussit malgre le mechant
        vm.deal(owner, 4 ether);
        vm.prank(owner);
        bank.distribute{value: 4 ether}();

        // Alice vient retirer son bonus elle-meme
        vm.prank(alice);
        bank.withdrawBonus();

        console2.log("Bonus d'Alice retire (ETH):", _eth(alice.balance));
        assertEq(alice.balance, 2 ether, "Alice recoit sa part (4 / 2 clients)");
    }
}
