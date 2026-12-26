// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract VaultVulnerable {
    mapping(address => uint256) public balances;

    event Deposit(address indexed user, uint256 amount);
    event Withdrawal(address indexed user, uint256 amount);

    function deposit() external payable {
        balances[msg.sender] += msg.value;
        emit Deposit(msg.sender, msg.value);
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "Solde nul");

        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Transfert echoue");

        balances[msg.sender] = 0;
        emit Withdrawal(msg.sender, amount);
    }
}
