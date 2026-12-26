// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title EtherBank — banque de laboratoire VOLONTAIREMENT VULNÉRABLE (4 failles)
/// @notice À déployer uniquement sur un réseau local, avec des fonds fictifs.
contract VulnerableBank {
    address public owner; // le gérant de la banque
    mapping(address => uint256) public balances; // solde de chaque client
    address[] public clients; // liste des clients, pour la distribution

    constructor() {
        owner = msg.sender;
    }

    /// Déposer de l'ETH dans la banque.
    function deposit() external payable {
        if (balances[msg.sender] == 0) clients.push(msg.sender);
        balances[msg.sender] += msg.value;
    }

    // ============== FAILLE 1 : REENTRANCY ==============
    // L'ETH part AVANT que le solde passe à zéro. Un contrat appelant peut
    // re-rentrer dans withdraw() et se faire payer plusieurs fois.
    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Solde nul");
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Echec");
        balances[msg.sender] = 0;
    }

    // ============== FAILLE 2 : ACCESS CONTROL ==============
    // setOwner() n'a aucune vérification : n'importe qui devient gérant,
    // puis vide la banque avec collectAll().
    function setOwner(address newOwner) external {
        owner = newOwner;
    }

    function collectAll() external {
        require(msg.sender == owner, "Pas owner");
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "Echec");
    }

    // ============== FAILLE 3 : TX.ORIGIN ==============
    // L'authentification utilise tx.origin. Si le gérant appelle un contrat
    // piégé, ce contrat peut appeler payFrom() en son nom.
    function payFrom(address payable to, uint256 amount) external {
        require(tx.origin == owner, "Pas owner");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "Echec");
    }

    // ============== FAILLE 4 : DENIAL OF SERVICE ==============
    // distribute() envoie l'ETH à chaque client dans une boucle. Si UN seul
    // client refuse l'ETH, tout l'appel échoue et personne n'est servi.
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
