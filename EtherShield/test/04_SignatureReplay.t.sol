// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ChequeVulnerable} from "../src/vulnerable/ChequeVulnerable.sol";
import {ChequeSecure} from "../src/secure/ChequeSecure.sol";

contract SignatureReplayTest is Test {
    ChequeVulnerable vulnerable;
    ChequeSecure secure;

    address alice;
    uint256 cleAlice;
    address payable bob = payable(makeAddr("bob"));

    uint256 constant NUMERO = 1;
    uint256 dateLimite;

    function setUp() public {
        (alice, cleAlice) = makeAddrAndKey("alice");
        vm.deal(alice, 40 ether);
        vm.startPrank(alice);
        vulnerable = new ChequeVulnerable{value: 10 ether}();
        secure = new ChequeSecure{value: 10 ether}();
        vm.stopPrank();
        dateLimite = block.timestamp + 1 days;
    }

    function test_Avant_UnChequeEncaisseDixFois() public {
        bytes memory signature = _signerChequeVulnerable(1 ether);

        for (uint256 i = 0; i < 10; i++) {
            vulnerable.cash(bob, 1 ether, signature);
        }

        emit log_named_decimal_uint("Montant du cheque signe", 1 ether, 18);
        emit log_named_decimal_uint("Montant encaisse       ", bob.balance, 18);
        assertEq(bob.balance, 10 ether);
        assertEq(address(vulnerable).balance, 0);
    }

    function test_Avant_ChequeValableSurUnAutreContrat() public {
        bytes memory signature = _signerChequeVulnerable(1 ether);
        vm.prank(alice);
        ChequeVulnerable autre = new ChequeVulnerable{value: 10 ether}();

        autre.cash(bob, 1 ether, signature);
        assertEq(bob.balance, 1 ether);
    }

    function test_Apres_DeuxiemeEncaissementRefuse() public {
        bytes memory signature = _signerChequeSecure();

        secure.cash(bob, 1 ether, NUMERO, dateLimite, signature);

        vm.expectRevert("Cheque deja encaisse");
        secure.cash(bob, 1 ether, NUMERO, dateLimite, signature);
        assertEq(bob.balance, 1 ether);
    }

    function test_Apres_NumeroFalsifieRefuse() public {
        bytes memory signature = _signerChequeSecure();

        vm.expectRevert("Signature invalide");
        secure.cash(bob, 1 ether, NUMERO + 1, dateLimite, signature);
    }

    function test_Apres_ChequeExpireRefuse() public {
        bytes memory signature = _signerChequeSecure();
        vm.warp(dateLimite + 1);

        vm.expectRevert("Cheque expire");
        secure.cash(bob, 1 ether, NUMERO, dateLimite, signature);
    }

    function test_Apres_ChequeRefuseSurAutreContrat() public {
        bytes memory signature = _signerChequeSecure();
        vm.prank(alice);
        ChequeSecure autre = new ChequeSecure{value: 10 ether}();

        vm.expectRevert("Signature invalide");
        autre.cash(bob, 1 ether, NUMERO, dateLimite, signature);
    }

    function test_Apres_ChequeRefuseSurAutreChaine() public {
        bytes memory signature = _signerChequeSecure();
        vm.chainId(999);

        vm.expectRevert("Signature invalide");
        secure.cash(bob, 1 ether, NUMERO, dateLimite, signature);
    }

    function _signerChequeVulnerable(uint256 montant) private view returns (bytes memory) {
        return _signer(MessageHashUtils.toEthSignedMessageHash(keccak256(abi.encode(bob, montant))));
    }

    function _signerChequeSecure() private view returns (bytes memory) {
        return _signer(secure.hashCheque(bob, 1 ether, NUMERO, dateLimite));
    }

    function _signer(bytes32 empreinte) private view returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(cleAlice, empreinte);
        return abi.encodePacked(r, s, v);
    }
}
