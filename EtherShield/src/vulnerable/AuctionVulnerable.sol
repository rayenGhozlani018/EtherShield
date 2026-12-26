// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract AuctionVulnerable {
    address public immutable seller;
    address public highestBidder;
    uint256 public highestBid;
    bool public closed;

    constructor() {
        seller = msg.sender;
    }

    function bid() external payable {
        require(!closed, "Enchere terminee");
        require(msg.value > highestBid, "Offre trop basse");

        address previousBidder = highestBidder;
        uint256 previousBid = highestBid;
        highestBidder = msg.sender;
        highestBid = msg.value;

        if (previousBidder != address(0)) {
            (bool ok,) = previousBidder.call{value: previousBid}("");
            require(ok, "Remboursement echoue");
        }
    }

    function close() external {
        require(msg.sender == seller, "Pas le vendeur");
        require(!closed, "Enchere terminee");
        closed = true;
        (bool ok,) = seller.call{value: highestBid}("");
        require(ok, "Transfert echoue");
    }
}
