// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract PuzzleVulnerable {
    bytes32 public immutable answerHash;
    address public winner;

    constructor(bytes32 _answerHash) payable {
        answerHash = _answerHash;
    }

    function solve(string calldata answer) external {
        require(winner == address(0), "Deja gagne");

        require(keccak256(bytes(answer)) == answerHash, "Mauvaise reponse");

        winner = msg.sender;
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Transfert echoue");
    }
}
