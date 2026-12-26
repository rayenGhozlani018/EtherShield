// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract AuctionSecure {
    address public immutable seller;
    address public highestBidder;
    uint256 public highestBid;
    bool public closed;
    mapping(address => uint256) public pendingReturns;

    constructor() {
        seller = msg.sender;
    }

    function bid() external payable {
        require(!closed, "Enchere terminee");
        require(msg.value > highestBid, "Offre trop basse");

        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
        }
        highestBidder = msg.sender;
        highestBid = msg.value;
    }

    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");
        pendingReturns[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "Transfert echoue");
    }

    function close() external {
        require(msg.sender == seller, "Pas le vendeur");
        require(!closed, "Enchere terminee");
        closed = true;
        (bool ok,) = seller.call{value: highestBid}("");
        require(ok, "Transfert echoue");
    }
}
