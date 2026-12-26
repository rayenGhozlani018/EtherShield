// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title EtherBank — la MÊME banque, CORRIGÉE (les 4 failles sont fermées)
contract SecureBank is ReentrancyGuard {
    address public owner;
    mapping(address => uint256) public balances;
    mapping(address => uint256) public bonus; // bonus à retirer (schéma "pull")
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

    // CORRECTION 1 : solde à zéro AVANT l'envoi (Checks-Effects-Interactions)
    //                + verrou nonReentrant.
    function withdraw() external nonReentrant {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Solde nul");
        balances[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Echec");
    }

    // CORRECTION 2 : seul le gérant actuel peut transmettre le rôle.
    function setOwner(address newOwner) external onlyOwner {
        owner = newOwner;
    }

    function collectAll() external onlyOwner nonReentrant {
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Echec");
    }

    // CORRECTION 3 : on vérifie l'appelant direct (msg.sender), pas tx.origin.
    function payFrom(address payable to, uint256 amount) external onlyOwner {
        (bool ok,) = to.call{value: amount}("");
        require(ok, "Echec");
    }

    // CORRECTION 4 : on NOTE ce qu'on doit (aucun envoi dans la boucle),
    //                puis chaque client vient retirer son bonus lui-même.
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
