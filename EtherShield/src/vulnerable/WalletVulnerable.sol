// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract WalletVulnerable {
    address public immutable owner;

    constructor() payable {
        owner = msg.sender;
    }

    receive() external payable {}

    function transfer(address payable to, uint256 amount) external {
        require(tx.origin == owner, "Pas le proprietaire");

        (bool ok,) = to.call{value: amount}("");
        require(ok, "Transfert echoue");
    }
}
