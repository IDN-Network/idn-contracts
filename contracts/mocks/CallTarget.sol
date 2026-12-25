// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Test double used by the multisig tests to observe executed calls.
contract CallTarget {
    uint256 public counter;
    error Boom();

    function increment() external payable {
        counter += 1;
    }

    function fail() external pure {
        revert Boom();
    }
}
