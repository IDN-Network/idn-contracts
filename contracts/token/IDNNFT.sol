// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "../utils/Ownable.sol";
import {IERC721Receiver} from "../interfaces/IERC721Receiver.sol";

/// @title IDNNFT
/// @notice A minimal ERC-721 collection with owner-controlled sequential minting.
/// @dev Implements ERC-165, ERC-721 and ERC-721 Metadata. Token ids start at 1.
///      Intended as a template; it has not been audited.
contract IDNNFT is Ownable {
    string public name;
    string public symbol;
    string public baseURI;

    /// @notice Id that the next minted token will receive.
    uint256 public nextTokenId = 1;

    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(uint256 => address) private _tokenApprovals;
    mapping(address => mapping(address => bool)) private _operatorApprovals;

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);
    event BaseURIUpdated(string baseURI);

    error NotFound(uint256 tokenId);
    error NotAuthorized(address caller, uint256 tokenId);
    error WrongFrom(address expected, address actual);
    error ReceiverRejected(address receiver);

    constructor(
        string memory name_,
        string memory symbol_,
        string memory baseURI_,
        address owner_
    ) Ownable(owner_) {
        name = name_;
        symbol = symbol_;
        baseURI = baseURI_;
    }

    /// @notice Replace the metadata base URI. Owner only.
    function setBaseURI(string calldata baseURI_) external onlyOwner {
        baseURI = baseURI_;
        emit BaseURIUpdated(baseURI_);
    }

    // -- ERC-165 ---------------------------------------------------------

    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return
            interfaceId == 0x01ffc9a7 || // ERC-165
            interfaceId == 0x80ac58cd || // ERC-721
            interfaceId == 0x5b5e139f; // ERC-721 Metadata
    }

    // -- ERC-721 views ---------------------------------------------------

    function balanceOf(address who) public view returns (uint256) {
        if (who == address(0)) revert ZeroAddress();
        return _balances[who];
    }

    function ownerOf(uint256 tokenId) public view returns (address owner_) {
        owner_ = _owners[tokenId];
        if (owner_ == address(0)) revert NotFound(tokenId);
    }

    function tokenURI(uint256 tokenId) external view returns (string memory) {
        ownerOf(tokenId);
        return string(abi.encodePacked(baseURI, _toString(tokenId)));
    }

    function getApproved(uint256 tokenId) external view returns (address) {
        ownerOf(tokenId);
        return _tokenApprovals[tokenId];
    }

    function isApprovedForAll(address owner_, address operator) external view returns (bool) {
        return _operatorApprovals[owner_][operator];
    }

    // -- ERC-721 mutations -----------------------------------------------

    function approve(address to, uint256 tokenId) external {
        address owner_ = ownerOf(tokenId);
        if (msg.sender != owner_ && !_operatorApprovals[owner_][msg.sender]) {
            revert NotAuthorized(msg.sender, tokenId);
        }
        _tokenApprovals[tokenId] = to;
        emit Approval(owner_, to, tokenId);
    }

    function setApprovalForAll(address operator, bool approved) external {
        _operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function transferFrom(address from, address to, uint256 tokenId) public {
        _transfer(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) external {
        safeTransferFrom(from, to, tokenId, "");
    }

    function safeTransferFrom(
        address from,
        address to,
        uint256 tokenId,
        bytes memory data
    ) public {
        _transfer(from, to, tokenId);
        if (to.code.length > 0) {
            bytes4 retval = IERC721Receiver(to).onERC721Received(msg.sender, from, tokenId, data);
            if (retval != IERC721Receiver.onERC721Received.selector) {
                revert ReceiverRejected(to);
            }
        }
    }

    // -- Minting & burning -----------------------------------------------

    /// @notice Mint the next token id to `to`. Owner only.
    function mint(address to) external onlyOwner returns (uint256 tokenId) {
        if (to == address(0)) revert ZeroAddress();
        tokenId = nextTokenId++;
        _owners[tokenId] = to;
        _balances[to] += 1;
        emit Transfer(address(0), to, tokenId);
    }

    /// @notice Burn a token. Callable by the owner of the token or an approved operator.
    function burn(uint256 tokenId) external {
        address owner_ = ownerOf(tokenId);
        if (!_isApprovedOrOwner(msg.sender, tokenId)) revert NotAuthorized(msg.sender, tokenId);
        delete _tokenApprovals[tokenId];
        _balances[owner_] -= 1;
        delete _owners[tokenId];
        emit Transfer(owner_, address(0), tokenId);
    }

    // -- Internal --------------------------------------------------------

    function _transfer(address from, address to, uint256 tokenId) internal {
        address owner_ = ownerOf(tokenId);
        if (owner_ != from) revert WrongFrom(owner_, from);
        if (to == address(0)) revert ZeroAddress();
        if (!_isApprovedOrOwner(msg.sender, tokenId)) revert NotAuthorized(msg.sender, tokenId);

        delete _tokenApprovals[tokenId];
        _balances[from] -= 1;
        _balances[to] += 1;
        _owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    function _isApprovedOrOwner(address spender, uint256 tokenId) internal view returns (bool) {
        address owner_ = _owners[tokenId];
        return
            spender == owner_ ||
            _tokenApprovals[tokenId] == spender ||
            _operatorApprovals[owner_][spender];
    }

    function _toString(uint256 value) internal pure returns (string memory) {
        if (value == 0) return "0";
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + (value % 10)));
            value /= 10;
        }
        return string(buffer);
    }
}
