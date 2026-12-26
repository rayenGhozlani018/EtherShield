// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {VaultVulnerable} from "../src/vulnerable/VaultVulnerable.sol";
import {WalletSecure} from "../src/secure/WalletSecure.sol";

contract FondamentauxTest is Test {
    VaultVulnerable vault;
    address alice = makeAddr("alice");

    function setUp() public {
        vault = new VaultVulnerable();
        vm.deal(alice, 10 ether);
    }

    function test_Payable_LeContratRecoitEtNoteLeDeposant() public {
        vm.prank(alice);
        vault.deposit{value: 3 ether}();

        assertEq(vault.balances(alice), 3 ether);
        assertEq(address(vault).balance, 3 ether);
    }

    function test_NonPayable_RefuseLEth() public {
        vm.prank(alice);
        (bool ok,) = address(vault).call{value: 1 ether}(abi.encodeCall(vault.withdraw, ()));
        assertFalse(ok);
    }

    function test_Storage_RienNEstSecret() public {
        vm.prank(alice);
        vault.deposit{value: 3 ether}();

        bytes32 slot = keccak256(abi.encode(alice, uint256(0)));
        assertEq(uint256(vm.load(address(vault), slot)), 3 ether);
    }

    function test_Gas_PremiereEcriturePlusChere() public {
        vm.startPrank(alice);

        uint256 avant = gasleft();
        vault.deposit{value: 1 ether}();
        uint256 premierDepot = avant - gasleft();

        avant = gasleft();
        vault.deposit{value: 1 ether}();
        uint256 deuxiemeDepot = avant - gasleft();

        emit log_named_uint("Gas du premier depot ", premierDepot);
        emit log_named_uint("Gas du deuxieme depot", deuxiemeDepot);
        assertGt(premierDepot, deuxiemeDepot);
    }

    function test_Evenement_DepositEstEmis() public {
        vm.expectEmit(address(vault));
        emit VaultVulnerable.Deposit(alice, 2 ether);

        vm.prank(alice);
        vault.deposit{value: 2 ether}();
    }

    function test_Transaction_UnEchecAnnuleTout() public {
        vm.prank(alice);
        WalletSecure wallet = new WalletSecure{value: 5 ether}();

        vm.expectRevert("Transfert echoue");
        vm.prank(alice);
        wallet.transfer(payable(alice), 6 ether);

        assertEq(address(wallet).balance, 5 ether);
    }

    function test_Signature_RetrouveLeSignataire() public {
        (address signataire, uint256 clePrivee) = makeAddrAndKey("signataire");
        bytes32 message = keccak256("Bonjour EtherShield");

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(clePrivee, message);
        assertEq(ecrecover(message, v, r, s), signataire);

        assertNotEq(ecrecover(keccak256("Autre message"), v, r, s), signataire);
    }
}
