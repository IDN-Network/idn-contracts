// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "../utils/Ownable.sol";

/// @title IDNToken
/// @notice A capped, owner-mintable ERC-20 token with burn support.
/// @dev Implements the standard ERC-20 surface (transfer, approve, transferFrom)
///      with a hard supply cap enforced at mint time. Intended as a template;
///      it has not been audited.
contract IDNToken is Ownable {
    string public constant name = "IDN Token";
    string public constant symbol = "IDN";
    uint8 public constant decimals = 18;

    /// @notice Maximum total supply that can ever exist.
    uint256 public immutable cap;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    error InsufficientBalance(uint256 available, uint256 required);
    error InsufficientAllowance(uint256 available, uint256 required);
    error CapExceeded(uint256 cap, uint256 attemptedTotal);

    constructor(address owner_, uint256 cap_, uint256 initialSupply) Ownable(owner_) {
        cap = cap_;
        if (initialSupply > 0) {
            _mint(owner_, initialSupply);
        }
    }

    // -- ERC-20 -----------------------------------------------------------

    function transfer(address to, uint256 value) external returns (bool) {
        _transfer(msg.sender, to, value);
        return true;
    }

    function approve(address spender, uint256 value) external returns (bool) {
        allowance[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    /// @notice Increase `spender`'s allowance by `addedValue`.
    function increaseAllowance(address spender, uint256 addedValue) external returns (bool) {
        if (spender == address(0)) revert ZeroAddress();
        uint256 updated = allowance[msg.sender][spender] + addedValue;
        allowance[msg.sender][spender] = updated;
        emit Approval(msg.sender, spender, updated);
        return true;
    }

    /// @notice Decrease `spender`'s allowance by `subtractedValue`.
    function decreaseAllowance(address spender, uint256 subtractedValue) external returns (bool) {
        uint256 current = allowance[msg.sender][spender];
        if (current < subtractedValue) revert InsufficientAllowance(current, subtractedValue);
        unchecked {
            allowance[msg.sender][spender] = current - subtractedValue;
        }
        emit Approval(msg.sender, spender, allowance[msg.sender][spender]);
        return true;
    }

    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        if (allowed != type(uint256).max) {
            if (allowed < value) revert InsufficientAllowance(allowed, value);
            unchecked {
                allowance[from][msg.sender] = allowed - value;
            }
        }
        _transfer(from, to, value);
        return true;
    }

    // -- Supply management -----------------------------------------------

    /// @notice Mint new tokens to `to`. Only the owner may mint, and never above `cap`.
    function mint(address to, uint256 value) external onlyOwner {
        _mint(to, value);
    }

    /// @notice Burn tokens from the caller's own balance.
    function burn(uint256 value) external {
        uint256 bal = balanceOf[msg.sender];
        if (bal < value) revert InsufficientBalance(bal, value);
        unchecked {
            balanceOf[msg.sender] = bal - value;
            totalSupply -= value;
        }
        emit Transfer(msg.sender, address(0), value);
    }

    // -- Internal --------------------------------------------------------

    function _transfer(address from, address to, uint256 value) internal {
        if (to == address(0)) revert ZeroAddress();
        uint256 bal = balanceOf[from];
        if (bal < value) revert InsufficientBalance(bal, value);
        unchecked {
            balanceOf[from] = bal - value;
            balanceOf[to] += value;
        }
        emit Transfer(from, to, value);
    }

    function _mint(address to, uint256 value) internal {
        if (to == address(0)) revert ZeroAddress();
        uint256 newTotal = totalSupply + value;
        if (newTotal > cap) revert CapExceeded(cap, newTotal);
        totalSupply = newTotal;
        unchecked {
            balanceOf[to] += value;
        }
        emit Transfer(address(0), to, value);
    }
}
