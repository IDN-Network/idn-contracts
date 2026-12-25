// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC721Receiver} from "../interfaces/IERC721Receiver.sol";

/// @notice Test double: a contract that accepts or rejects ERC-721 safe transfers.
contract ERC721ReceiverMock is IERC721Receiver {
    bool public immutable accept;
    uint256 public lastTokenId;

    constructor(bool accept_) {
        accept = accept_;
    }

    function onERC721Received(
        address,
        address,
        uint256 tokenId,
        bytes calldata
    ) external override returns (bytes4) {
        lastTokenId = tokenId;
        return accept ? IERC721Receiver.onERC721Received.selector : bytes4(0);
    }
}
