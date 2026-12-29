// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "../utils/Ownable.sol";
import {RateLimiter} from "../utils/RateLimiter.sol";

/// @dev Test harness that consumes the limiter on demand.
contract RateLimiterMock is Ownable, RateLimiter {
    constructor(address owner_) Ownable(owner_) {}

    function setLimit(uint256 limit, uint256 window) external onlyOwner {
        _setRateLimit(limit, window);
    }

    function consume(uint256 amount) external {
        _consumeRate(amount);
    }
}
