// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title IERC721Receiver
/// @notice Contracts that receive ERC-721 tokens via `safeTransferFrom` must implement this.
interface IERC721Receiver {
    function onERC721Received(
        address operator,
        address from,
        uint256 tokenId,
        bytes calldata data
    ) external returns (bytes4);
}
