// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ReentrancyGuard} from "../utils/ReentrancyGuard.sol";

/// @title MultiSigWallet
/// @notice An M-of-N multisignature wallet. Any owner can submit a transaction,
///         owners confirm it, and once `required` confirmations are reached any
///         owner can execute it. Owners may revoke confirmations before execution.
/// @dev Intended as a template; it has not been audited.
contract MultiSigWallet is ReentrancyGuard {
    struct Transaction {
        address to;
        uint256 value;
        bytes data;
        bool executed;
        uint256 numConfirmations;
    }

    address[] public owners;
    mapping(address => bool) public isOwner;
    uint256 public required;

    Transaction[] public transactions;
    mapping(uint256 => mapping(address => bool)) public isConfirmed;

    event Deposit(address indexed sender, uint256 amount, uint256 balance);
    event Submit(uint256 indexed txId, address indexed submitter);
    event Confirm(address indexed owner, uint256 indexed txId);
    event Revoke(address indexed owner, uint256 indexed txId);
    event Execute(uint256 indexed txId);

    error NotOwner(address caller);
    error InvalidOwners();
    error InvalidRequired(uint256 required, uint256 ownerCount);
    error TxDoesNotExist(uint256 txId);
    error TxAlreadyExecuted(uint256 txId);
    error TxAlreadyConfirmed(uint256 txId, address owner);
    error TxNotConfirmed(uint256 txId, address owner);
    error NotEnoughConfirmations(uint256 have, uint256 needed);
    error ExecutionFailed(uint256 txId);

    modifier onlyOwner() {
        if (!isOwner[msg.sender]) revert NotOwner(msg.sender);
        _;
    }

    modifier txExists(uint256 txId) {
        if (txId >= transactions.length) revert TxDoesNotExist(txId);
        _;
    }

    modifier notExecuted(uint256 txId) {
        if (transactions[txId].executed) revert TxAlreadyExecuted(txId);
        _;
    }

    constructor(address[] memory owners_, uint256 required_) {
        if (owners_.length == 0) revert InvalidOwners();
        if (required_ == 0 || required_ > owners_.length) {
            revert InvalidRequired(required_, owners_.length);
        }
        for (uint256 i = 0; i < owners_.length; i++) {
            address o = owners_[i];
            if (o == address(0) || isOwner[o]) revert InvalidOwners();
            isOwner[o] = true;
            owners.push(o);
        }
        required = required_;
    }

    receive() external payable {
        emit Deposit(msg.sender, msg.value, address(this).balance);
    }

    /// @notice Propose a transaction. The submitter's confirmation is recorded automatically.
    function submit(address to, uint256 value, bytes calldata data)
        external
        onlyOwner
        returns (uint256 txId)
    {
        txId = transactions.length;
        transactions.push(
            Transaction({to: to, value: value, data: data, executed: false, numConfirmations: 0})
        );
        emit Submit(txId, msg.sender);
        _confirm(txId);
    }

    function confirm(uint256 txId) external onlyOwner txExists(txId) notExecuted(txId) {
        _confirm(txId);
    }

    function revoke(uint256 txId) external onlyOwner txExists(txId) notExecuted(txId) {
        if (!isConfirmed[txId][msg.sender]) revert TxNotConfirmed(txId, msg.sender);
        isConfirmed[txId][msg.sender] = false;
        transactions[txId].numConfirmations -= 1;
        emit Revoke(msg.sender, txId);
    }

    function execute(uint256 txId)
        external
        onlyOwner
        txExists(txId)
        notExecuted(txId)
        nonReentrant
    {
        Transaction storage t = transactions[txId];
        if (t.numConfirmations < required) {
            revert NotEnoughConfirmations(t.numConfirmations, required);
        }
        // Effects before interaction.
        t.executed = true;
        (bool ok, ) = t.to.call{value: t.value}(t.data);
        if (!ok) revert ExecutionFailed(txId);
        emit Execute(txId);
    }

    // -- views -----------------------------------------------------------

    function getOwners() external view returns (address[] memory) {
        return owners;
    }

    function getTransactionCount() external view returns (uint256) {
        return transactions.length;
    }

    /// @notice Return a submitted transaction by id.
    function getTransaction(uint256 txId)
        external
        view
        txExists(txId)
        returns (address to, uint256 value, bytes memory data, bool executed, uint256 numConfirmations)
    {
        Transaction storage t = transactions[txId];
        return (t.to, t.value, t.data, t.executed, t.numConfirmations);
    }

    // -- internal --------------------------------------------------------

    function _confirm(uint256 txId) internal {
        if (isConfirmed[txId][msg.sender]) revert TxAlreadyConfirmed(txId, msg.sender);
        isConfirmed[txId][msg.sender] = true;
        transactions[txId].numConfirmations += 1;
        emit Confirm(msg.sender, txId);
    }
}
