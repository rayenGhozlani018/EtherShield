// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

contract ChequeSecure is EIP712 {
    bytes32 private constant CHEQUE_TYPEHASH =
        keccak256("Cheque(address to,uint256 amount,uint256 nonce,uint256 deadline)");

    address public immutable owner;
    mapping(uint256 => bool) public usedNonces;

    constructor() payable EIP712("EtherShield Cheque", "1") {
        owner = msg.sender;
    }

    function cash(address payable to, uint256 amount, uint256 nonce, uint256 deadline, bytes calldata signature)
        external
    {
        require(block.timestamp <= deadline, "Cheque expire");
        require(!usedNonces[nonce], "Cheque deja encaisse");
        bytes32 digest = hashCheque(to, amount, nonce, deadline);
        require(ECDSA.recover(digest, signature) == owner, "Signature invalide");

        usedNonces[nonce] = true;

        (bool ok,) = to.call{value: amount}("");
        require(ok, "Transfert echoue");
    }

    function hashCheque(address to, uint256 amount, uint256 nonce, uint256 deadline) public view returns (bytes32) {
        return _hashTypedDataV4(keccak256(abi.encode(CHEQUE_TYPEHASH, to, amount, nonce, deadline)));
    }
}
