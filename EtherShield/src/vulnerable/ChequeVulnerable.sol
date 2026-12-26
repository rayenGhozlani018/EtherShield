// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

contract ChequeVulnerable {
    address public immutable owner;

    constructor() payable {
        owner = msg.sender;
    }

    function cash(address payable to, uint256 amount, bytes calldata signature) external {
        bytes32 digest = MessageHashUtils.toEthSignedMessageHash(keccak256(abi.encode(to, amount)));
        require(ECDSA.recover(digest, signature) == owner, "Signature invalide");

        (bool ok,) = to.call{value: amount}("");
        require(ok, "Transfert echoue");
    }
}
