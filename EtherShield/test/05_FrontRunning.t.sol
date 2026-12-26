// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PuzzleVulnerable} from "../src/vulnerable/PuzzleVulnerable.sol";
import {PuzzleSecure} from "../src/secure/PuzzleSecure.sol";

contract FrontRunningTest is Test {
    string constant REPONSE = "satoshi";
    bytes32 constant SEL = keccak256("secret d'Alice");

    PuzzleVulnerable vulnerable;
    PuzzleSecure secure;

    address alice = makeAddr("alice");
    address mallory = makeAddr("mallory");

    function setUp() public {
        bytes32 empreinte = keccak256(bytes(REPONSE));
        vulnerable = new PuzzleVulnerable{value: 10 ether}(empreinte);
        secure = new PuzzleSecure{value: 10 ether}(empreinte, 1 hours);
    }

    function test_Avant_CopieurPasseDevant() public {
        vm.prank(mallory);
        vulnerable.solve(REPONSE);

        vm.expectRevert("Deja gagne");
        vm.prank(alice);
        vulnerable.solve(REPONSE);

        emit log_named_decimal_uint("Gain d'Alice   (a trouve)", alice.balance, 18);
        emit log_named_decimal_uint("Gain de Mallory (a copie)", mallory.balance, 18);
        assertEq(mallory.balance, 10 ether);
        assertEq(alice.balance, 0);
    }

    function test_Apres_CopieurArriveTropTard() public {
        bytes32 enveloppe = secure.computeCommitment(alice, REPONSE, SEL);
        vm.prank(alice);
        secure.commit(enveloppe);

        vm.warp(secure.commitEnd());
        bytes32 copie = secure.computeCommitment(mallory, REPONSE, SEL);

        vm.startPrank(mallory);
        vm.expectRevert("Phase commit terminee");
        secure.commit(copie);
        vm.expectRevert("Enveloppe invalide");
        secure.reveal(REPONSE, SEL);
        vm.stopPrank();

        vm.prank(alice);
        secure.reveal(REPONSE, SEL);
        assertEq(secure.winner(), alice);
        assertEq(alice.balance, 10 ether);
    }

    function test_Apres_CopierLEnveloppeNeSertARien() public {
        bytes32 enveloppe = secure.computeCommitment(alice, REPONSE, SEL);
        vm.prank(mallory);
        secure.commit(enveloppe);

        vm.warp(secure.commitEnd());
        vm.expectRevert("Enveloppe invalide");
        vm.prank(mallory);
        secure.reveal(REPONSE, SEL);
    }

    function test_Apres_RevelerTropTotRefuse() public {
        bytes32 enveloppe = secure.computeCommitment(alice, REPONSE, SEL);
        vm.startPrank(alice);
        secure.commit(enveloppe);

        vm.expectRevert("Phase reveal pas ouverte");
        secure.reveal(REPONSE, SEL);
        vm.stopPrank();
    }
}
