// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {SafeTransfer} from "../utils/SafeTransfer.sol";

/// @dev Test harness that invokes the SafeTransfer library.
contract SafeTransferCaller {
    function transfer(address token, address to, uint256 amount) external {
        SafeTransfer.safeTransfer(token, to, amount);
    }

    function transferFrom(address token, address from, address to, uint256 amount) external {
        SafeTransfer.safeTransferFrom(token, from, to, amount);
    }
}
