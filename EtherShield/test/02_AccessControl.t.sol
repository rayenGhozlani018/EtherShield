// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {TokenVulnerable} from "../src/vulnerable/TokenVulnerable.sol";
import {TokenSecure} from "../src/secure/TokenSecure.sol";

contract AccessControlTest is Test {
    uint256 constant PLAFOND = 1_000 ether;

    TokenVulnerable vulnerable;
    TokenSecure secure;

    address admin = makeAddr("admin");
    address minter = makeAddr("minter");
    address mallory = makeAddr("mallory");

    function setUp() public {
        vulnerable = new TokenVulnerable(PLAFOND);
        secure = new TokenSecure(PLAFOND, admin, minter);
    }

    function test_Avant_NimporteQuiCreeDesTokens() public {
        emit log_named_decimal_uint("Tokens de Mallory avant", vulnerable.balanceOf(mallory), 18);

        vm.startPrank(mallory);
        vulnerable.setMinter(mallory);
        vulnerable.setMaxSupply(type(uint256).max);
        vulnerable.mint(mallory, 1_000_000 ether);
        vm.stopPrank();

        emit log_named_decimal_uint("Tokens de Mallory apres", vulnerable.balanceOf(mallory), 18);
        assertEq(vulnerable.balanceOf(mallory), 1_000_000 ether);
    }

    function test_Apres_AttaquantSansRoleRefuse() public {
        bytes32 adminRole = secure.DEFAULT_ADMIN_ROLE();
        bytes32 minterRole = secure.MINTER_ROLE();
        vm.startPrank(mallory);

        _attendreRefus(mallory, adminRole);
        secure.grantRole(minterRole, mallory);

        _attendreRefus(mallory, adminRole);
        secure.setMaxSupply(type(uint256).max);

        _attendreRefus(mallory, minterRole);
        secure.mint(mallory, 1);

        vm.stopPrank();
        assertEq(secure.totalSupply(), 0);
        assertEq(secure.maxSupply(), PLAFOND);
    }

    function test_Apres_ChaqueRoleASaMission() public {
        vm.prank(minter);
        secure.mint(minter, 100 ether);
        assertEq(secure.balanceOf(minter), 100 ether);

        vm.prank(admin);
        secure.setMaxSupply(2_000 ether);
        assertEq(secure.maxSupply(), 2_000 ether);

        _attendreRefus(minter, secure.DEFAULT_ADMIN_ROLE());
        vm.prank(minter);
        secure.setMaxSupply(5_000 ether);
    }

    function _attendreRefus(address compte, bytes32 role) private {
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, compte, role));
    }
}
