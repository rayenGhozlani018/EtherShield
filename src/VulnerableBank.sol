// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract VulnerableBank {
    address public owner;
    mapping(address => uint256) public balances;
    address[] public clients;

    constructor() {
        owner = msg.sender;
    }

    function deposit() external payable {
        if (balances[msg.sender] == 0) clients.push(msg.sender);
        balances[msg.sender] += msg.value;
    }

    // FAILLE 1 : Reentrancy
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Solde nul");
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Echec");
        balances[msg.sender] = 0;
    }

    // FAILLE 2 : Controle d'acces
    function setOwner(address newOwner) external {
        owner = newOwner;
    }

    function collectAll() external {
        require(msg.sender == owner, "Pas owner");
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Echec");
    }

    // FAILLE 3 : tx.origin
    function payFrom(address payable to, uint256 amount) external {
        require(tx.origin == owner, "Pas owner");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "Echec");
    }

    // FAILLE 4 : Deni de service
    function distribute() external payable {
        require(clients.length > 0, "Aucun client");
        uint256 part = msg.value / clients.length;
        for (uint256 i = 0; i < clients.length; i++) {
            (bool ok,) = clients[i].call{value: part}("");
            require(ok, "Echec distribution");
        }
    }

    receive() external payable {}
}
