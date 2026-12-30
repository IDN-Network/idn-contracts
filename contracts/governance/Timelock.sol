// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "../utils/Ownable.sol";
import {ReentrancyGuard} from "../utils/ReentrancyGuard.sol";

/// @title Timelock
/// @notice Queue, execute or cancel delayed operations after a minimum delay.
/// @dev The owner is the proposer and executor. `eta` is a Unix timestamp and
///      must be at least `block.timestamp + delay`. Intended as a template;
///      it has not been audited.
contract Timelock is Ownable, ReentrancyGuard {
    uint256 public constant GRACE_PERIOD = 14 days;

    uint256 public delay;

    mapping(bytes32 => bool) public queued;

    event DelayUpdated(uint256 previousDelay, uint256 newDelay);
    event Queued(bytes32 indexed id, address indexed target, uint256 value, bytes data, uint256 eta);
    event Executed(bytes32 indexed id, address indexed target, uint256 value, bytes data, uint256 eta);
    event Cancelled(bytes32 indexed id);

    error InvalidDelay(uint256 delay);
    error InvalidEta(uint256 eta, uint256 earliest);
    error AlreadyQueued(bytes32 id);
    error NotQueued(bytes32 id);
    error TooEarly(uint256 eta, uint256 nowTs);
    error Expired(uint256 eta, uint256 nowTs);
    error ExecutionFailed(bytes32 id);

    constructor(address owner_, uint256 delay_) Ownable(owner_) {
        _setDelay(delay_);
    }

    /// @notice Change the minimum delay. Owner only. Does not affect already queued ids
    ///         except through the eta recorded at queue time.
    function setDelay(uint256 newDelay) external onlyOwner {
        _setDelay(newDelay);
    }

    /// @notice Queue a delayed call. `eta` must be at least now + delay.
    function queue(
        address target,
        uint256 value,
        bytes calldata data,
        uint256 eta
    ) external onlyOwner returns (bytes32 id) {
        if (target == address(0)) revert ZeroAddress();
        uint256 earliest = block.timestamp + delay;
        if (eta < earliest) revert InvalidEta(eta, earliest);
        id = hashOperation(target, value, data, eta);
        if (queued[id]) revert AlreadyQueued(id);
        queued[id] = true;
        emit Queued(id, target, value, data, eta);
    }

    /// @notice Cancel a queued operation. Owner only.
    function cancel(bytes32 id) external onlyOwner {
        if (!queued[id]) revert NotQueued(id);
        queued[id] = false;
        emit Cancelled(id);
    }

    /// @notice Execute a queued operation after `eta` and within the grace period.
    function execute(
        address target,
        uint256 value,
        bytes calldata data,
        uint256 eta
    ) external payable onlyOwner nonReentrant returns (bytes memory) {
        bytes32 id = hashOperation(target, value, data, eta);
        if (!queued[id]) revert NotQueued(id);
        if (block.timestamp < eta) revert TooEarly(eta, block.timestamp);
        if (block.timestamp > eta + GRACE_PERIOD) revert Expired(eta, block.timestamp);

        queued[id] = false;
        (bool ok, bytes memory result) = target.call{value: value}(data);
        if (!ok) revert ExecutionFailed(id);
        emit Executed(id, target, value, data, eta);
        return result;
    }

    /// @notice Deterministic id for a queued operation.
    function hashOperation(
        address target,
        uint256 value,
        bytes calldata data,
        uint256 eta
    ) public pure returns (bytes32) {
        return keccak256(abi.encode(target, value, data, eta));
    }

    receive() external payable {}

    function _setDelay(uint256 newDelay) internal {
        if (newDelay == 0) revert InvalidDelay(newDelay);
        emit DelayUpdated(delay, newDelay);
        delay = newDelay;
    }
}
