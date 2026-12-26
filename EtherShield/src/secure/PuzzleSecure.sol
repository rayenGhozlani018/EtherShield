// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract PuzzleSecure {
    bytes32 public immutable answerHash;
    uint256 public immutable commitEnd;
    address public winner;
    mapping(address => bytes32) public commitments;

    constructor(bytes32 _answerHash, uint256 commitDuration) payable {
        answerHash = _answerHash;
        commitEnd = block.timestamp + commitDuration;
    }

    function commit(bytes32 commitment) external {
        require(block.timestamp < commitEnd, "Phase commit terminee");
        commitments[msg.sender] = commitment;
    }

    function reveal(string calldata answer, bytes32 salt) external {
        require(block.timestamp >= commitEnd, "Phase reveal pas ouverte");
        require(winner == address(0), "Deja gagne");
        require(commitments[msg.sender] == computeCommitment(msg.sender, answer, salt), "Enveloppe invalide");
        require(keccak256(bytes(answer)) == answerHash, "Mauvaise reponse");

        winner = msg.sender;
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Transfert echoue");
    }

    function computeCommitment(address player, string calldata answer, bytes32 salt) public pure returns (bytes32) {
        return keccak256(abi.encode(player, answer, salt));
    }
}
