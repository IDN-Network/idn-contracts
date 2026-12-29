// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title RateLimiter
/// @notice Sliding-window outflow cap for bridges and treasuries.
/// @dev A `limit` of zero disables the cap so a contract can start unrestricted
///      and tighten the limit later. Windows are measured in seconds against
///      `block.timestamp`.
abstract contract RateLimiter {
    uint256 public rateLimit;
    uint256 public rateWindow;
    uint256 public windowStart;
    uint256 public windowSpent;

    event RateLimitUpdated(uint256 limit, uint256 window);
    event RateConsumed(uint256 amount, uint256 spent, uint256 windowStart);

    error RateLimitExceeded(uint256 requested, uint256 remaining);
    error InvalidRateWindow();

    /// @notice Remaining outflow allowed in the current window.
    /// @dev Returns `type(uint256).max` when the limiter is disabled.
    function remainingQuota() public view returns (uint256) {
        if (rateLimit == 0) return type(uint256).max;
        uint256 spent = windowSpent;
        if (block.timestamp >= windowStart + rateWindow) {
            spent = 0;
        }
        return spent >= rateLimit ? 0 : rateLimit - spent;
    }

    function _setRateLimit(uint256 limit, uint256 window) internal {
        if (limit > 0 && window == 0) revert InvalidRateWindow();
        rateLimit = limit;
        rateWindow = window;
        windowStart = block.timestamp;
        windowSpent = 0;
        emit RateLimitUpdated(limit, window);
    }

    function _consumeRate(uint256 amount) internal {
        if (rateLimit == 0) return;
        if (block.timestamp >= windowStart + rateWindow) {
            windowStart = block.timestamp;
            windowSpent = 0;
        }
        uint256 remaining = remainingQuota();
        if (amount > remaining) revert RateLimitExceeded(amount, remaining);
        windowSpent += amount;
        emit RateConsumed(amount, windowSpent, windowStart);
    }
}
