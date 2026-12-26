// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract TokenVulnerable is ERC20 {
    address public minter;
    uint256 public maxSupply;

    constructor(uint256 _maxSupply) ERC20("EtherShield Token", "EST") {
        minter = msg.sender;
        maxSupply = _maxSupply;
    }

    function setMinter(address newMinter) external {
        minter = newMinter;
    }

    function setMaxSupply(uint256 newMaxSupply) external {
        maxSupply = newMaxSupply;
    }

    function mint(address to, uint256 amount) external {
        require(msg.sender == minter, "Pas le minter");
        require(totalSupply() + amount <= maxSupply, "Plafond depasse");
        _mint(to, amount);
    }
}
