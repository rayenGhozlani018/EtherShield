// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract SecureBank is ReentrancyGuard {
    address public owner;
    mapping(address => uint256) public balances;
    mapping(address => uint256) public bonus;
    address[] public clients;

    constructor() {
        owner = msg.sender;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Pas owner");
        _;
    }

    function deposit() external payable {
        if (balances[msg.sender] == 0) clients.push(msg.sender);
        balances[msg.sender] += msg.value;
    }

    // FAILLE 1 : Reentrancy
    function withdraw() external nonReentrant {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Solde nul");
        balances[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Echec");
    }

    // FAILLE 2 : Controle d'acces
    function setOwner(address newOwner) external onlyOwner {
        owner = newOwner;
    }

    function collectAll() external onlyOwner nonReentrant {
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Echec");
    }

    // FAILLE 3 : tx.origin
    function payFrom(address payable to, uint256 amount) external onlyOwner {
        (bool ok,) = to.call{value: amount}("");
        require(ok, "Echec");
    }

    // FAILLE 4 : Deni de service
    function distribute() external payable {
        require(clients.length > 0, "Aucun client");
        uint256 part = msg.value / clients.length;
        for (uint256 i = 0; i < clients.length; i++) {
            bonus[clients[i]] += part;
        }
    }

    function withdrawBonus() external nonReentrant {
        uint256 amount = bonus[msg.sender];
        require(amount > 0, "Rien a retirer");
        bonus[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Echec");
    }
}
