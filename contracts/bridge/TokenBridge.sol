// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "../interfaces/IERC20.sol";
import {Ownable} from "../utils/Ownable.sol";
import {Pausable} from "../utils/Pausable.sol";
import {ReentrancyGuard} from "../utils/ReentrancyGuard.sol";
import {SafeTransfer} from "../utils/SafeTransfer.sol";

/// @title TokenBridge
/// @notice Lock-and-release bridge for a single ERC-20 token.
/// @dev Flow:
///      1. Users call `deposit` to lock tokens in this vault. A `Deposit` event
///         with a monotonically increasing nonce is emitted for off-chain relayers.
///      2. Withdrawals happen on the other side of the bridge. Once that side has
///         burned tokens, a quorum of relayers calls `attest` with the same
///         (recipient, amount, withdrawalNonce) tuple.
///      3. When `threshold` distinct relayers have attested, the withdrawal is
///         marked processed and tokens are released exactly once.
///      Replay protection: each withdrawal id can be processed at most once.
///      Intended as a template; it has not been audited.
contract TokenBridge is Ownable, ReentrancyGuard, Pausable {
    address public immutable token;

    uint256 public threshold;
    uint256 public relayerCount;
    uint256 public depositNonce;

    mapping(address => bool) public isRelayer;
    mapping(bytes32 => uint256) public attestationCount;
    mapping(bytes32 => mapping(address => bool)) public hasAttested;
    mapping(bytes32 => bool) public processed;

    event Deposit(
        uint256 indexed nonce,
        address indexed sender,
        address indexed recipient,
        uint256 amount
    );
    event Attested(bytes32 indexed withdrawalId, address indexed relayer, uint256 count);
    event Released(bytes32 indexed withdrawalId, address indexed recipient, uint256 amount);
    event RelayerUpdated(address indexed relayer, bool active);
    event ThresholdUpdated(uint256 threshold);

    error NotRelayer(address caller);
    error AlreadyRelayer(address relayer);
    error NotRelayerMember(address relayer);
    error InvalidThreshold(uint256 threshold, uint256 relayerCount);
    error AlreadyAttested(bytes32 withdrawalId, address relayer);
    error AlreadyProcessed(bytes32 withdrawalId);
    error ZeroAmount();

    modifier onlyRelayer() {
        if (!isRelayer[msg.sender]) revert NotRelayer(msg.sender);
        _;
    }

    constructor(address owner_, address token_, uint256 threshold_) Ownable(owner_) {
        if (token_ == address(0)) revert ZeroAddress();
        // A zero threshold would let a single attestation release funds.
        if (threshold_ == 0) revert InvalidThreshold(threshold_, 0);
        token = token_;
        threshold = threshold_;
    }

    /// @notice Pause deposits and withdrawals. Owner only.
    function pause() external onlyOwner {
        _pause();
    }

    /// @notice Resume deposits and withdrawals. Owner only.
    function unpause() external onlyOwner {
        _unpause();
    }

    // -- Relayer management (owner) -------------------------------------

    function addRelayer(address relayer) external onlyOwner {
        if (relayer == address(0)) revert ZeroAddress();
        if (isRelayer[relayer]) revert AlreadyRelayer(relayer);
        isRelayer[relayer] = true;
        relayerCount += 1;
        emit RelayerUpdated(relayer, true);
    }

    function removeRelayer(address relayer) external onlyOwner {
        if (!isRelayer[relayer]) revert NotRelayerMember(relayer);
        isRelayer[relayer] = false;
        relayerCount -= 1;
        _checkThreshold(threshold, relayerCount);
        emit RelayerUpdated(relayer, false);
    }

    function setThreshold(uint256 newThreshold) external onlyOwner {
        _checkThreshold(newThreshold, relayerCount);
        threshold = newThreshold;
        emit ThresholdUpdated(newThreshold);
    }

    // -- User flow -------------------------------------------------------

    /// @notice Lock `amount` tokens in the vault for `recipient` on the destination side.
    /// @dev Caller must approve this contract for `amount` first.
    function deposit(address recipient, uint256 amount) external nonReentrant whenNotPaused {
        if (recipient == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        uint256 nonce = depositNonce++;
        SafeTransfer.safeTransferFrom(token, msg.sender, address(this), amount);
        emit Deposit(nonce, msg.sender, recipient, amount);
    }

    // -- Relayer flow ----------------------------------------------------

    /// @notice Record this relayer's attestation for a withdrawal. Releases tokens
    ///         once the threshold is reached.
    function attest(
        address recipient,
        uint256 amount,
        uint256 withdrawalNonce
    ) external onlyRelayer nonReentrant whenNotPaused {
        if (recipient == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();

        bytes32 id = withdrawalId(recipient, amount, withdrawalNonce);
        if (processed[id]) revert AlreadyProcessed(id);
        if (hasAttested[id][msg.sender]) revert AlreadyAttested(id, msg.sender);

        hasAttested[id][msg.sender] = true;
        uint256 count = ++attestationCount[id];
        emit Attested(id, msg.sender, count);

        if (count >= threshold) {
            // Effects before interaction.
            processed[id] = true;
            SafeTransfer.safeTransfer(token, recipient, amount);
            emit Released(id, recipient, amount);
        }
    }

    // -- views -----------------------------------------------------------

    /// @notice ERC-20 balance currently locked in this vault.
    function lockedBalance() external view returns (uint256) {
        try IERC20(token).balanceOf(address(this)) returns (uint256 balance) {
            return balance;
        } catch {
            return 0;
        }
    }

    /// @notice Deterministic id for a withdrawal, shared by all relayers.
    function withdrawalId(
        address recipient,
        uint256 amount,
        uint256 withdrawalNonce
    ) public view returns (bytes32) {
        return keccak256(abi.encode(block.chainid, address(this), recipient, amount, withdrawalNonce));
    }

    // -- internal --------------------------------------------------------

    function _checkThreshold(uint256 t, uint256 count) internal pure {
        if (t == 0 || t > count) revert InvalidThreshold(t, count);
    }
}
