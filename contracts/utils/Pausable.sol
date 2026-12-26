// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Pausable
/// @notice Emergency pause switch for contracts that need a circuit breaker.
/// @dev Inherit and apply `whenNotPaused` / `whenPaused` to the entry points
///      that should respect the switch. Concrete contracts expose pause and
///      unpause under their own access control.
abstract contract Pausable {
    bool private _paused;

    error EnforcedPause();
    error ExpectedPause();

    event Paused(address account);
    event Unpaused(address account);

    /// @notice Whether the contract is currently paused.
    function paused() public view returns (bool) {
        return _paused;
    }

    modifier whenNotPaused() {
        if (_paused) revert EnforcedPause();
        _;
    }

    modifier whenPaused() {
        if (!_paused) revert ExpectedPause();
        _;
    }

    function _pause() internal whenNotPaused {
        _paused = true;
        emit Paused(msg.sender);
    }

    function _unpause() internal whenPaused {
        _paused = false;
        emit Unpaused(msg.sender);
    }
}
