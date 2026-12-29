// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "../utils/Ownable.sol";
import {ReentrancyGuard} from "../utils/ReentrancyGuard.sol";
import {SafeTransfer} from "../utils/SafeTransfer.sol";

/// @title TokenVesting
/// @notice Linear vesting wallet with an optional cliff.
/// @dev Tokens must be transferred in after deployment. Anyone may call
///      `release` to push the currently vested amount to the beneficiary.
///      Intended as a template; it has not been audited.
contract TokenVesting is Ownable, ReentrancyGuard {
    using SafeTransfer for address;

    address public immutable token;
    address public immutable beneficiary;
    uint64 public immutable start;
    uint64 public immutable cliff;
    uint64 public immutable duration;

    uint256 public released;

    event Released(address indexed beneficiary, uint256 amount);

    error ZeroAmount();
    error NothingToRelease();
    error InvalidSchedule();

    /// @param owner_ Account that can recover unrelated tokens accidentally sent here.
    /// @param token_ ERC-20 being vested.
    /// @param beneficiary_ Recipient of vested tokens.
    /// @param start_ Unix timestamp at which vesting starts.
    /// @param cliffDuration Seconds after `start_` before any tokens vest.
    /// @param duration_ Total vesting length in seconds, cliff included.
    constructor(
        address owner_,
        address token_,
        address beneficiary_,
        uint64 start_,
        uint64 cliffDuration,
        uint64 duration_
    ) Ownable(owner_) {
        if (token_ == address(0) || beneficiary_ == address(0)) revert ZeroAddress();
        if (duration_ == 0 || cliffDuration > duration_) revert InvalidSchedule();
        token = token_;
        beneficiary = beneficiary_;
        start = start_;
        cliff = start_ + cliffDuration;
        duration = duration_;
    }

    /// @notice Tokens vested at `timestamp`, including amounts already released.
    function vestedAmount(uint64 timestamp) public view returns (uint256) {
        uint256 balance = _tokenBalance();
        uint256 total = balance + released;
        if (timestamp < cliff) return 0;
        if (timestamp >= start + duration) return total;
        return (total * (timestamp - start)) / duration;
    }

    /// @notice Tokens that can be released right now.
    function releasable() public view returns (uint256) {
        return vestedAmount(uint64(block.timestamp)) - released;
    }

    /// @notice Transfer the currently releasable amount to the beneficiary.
    function release() external nonReentrant {
        uint256 amount = releasable();
        if (amount == 0) revert NothingToRelease();
        released += amount;
        token.safeTransfer(beneficiary, amount);
        emit Released(beneficiary, amount);
    }

    /// @notice Recover ERC-20 tokens that are not the vested asset.
    function recoverOther(address other, address to, uint256 amount) external onlyOwner {
        if (other == token) revert ZeroAmount();
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        other.safeTransfer(to, amount);
    }

    function _tokenBalance() internal view returns (uint256) {
        (bool ok, bytes memory data) = token.staticcall(
            abi.encodeWithSelector(0x70a08231, address(this))
        );
        if (!ok || data.length < 32) return 0;
        return abi.decode(data, (uint256));
    }
}
