// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title SafeTransfer
/// @notice ERC-20 transfer helpers that accept both boolean-returning tokens
///         and tokens that return no value (USDT-style).
/// @dev A failed call, or a successful call that returns `false`, reverts with
///      `TransferFailed`.
library SafeTransfer {
    error TransferFailed();

    /// @notice Call `token.transfer(to, amount)` and require success.
    function safeTransfer(address token, address to, uint256 amount) internal {
        _call(token, abi.encodeWithSelector(0xa9059cbb, to, amount));
    }

    /// @notice Call `token.transferFrom(from, to, amount)` and require success.
    function safeTransferFrom(address token, address from, address to, uint256 amount) internal {
        _call(token, abi.encodeWithSelector(0x23b872dd, from, to, amount));
    }

    function _call(address token, bytes memory data) private {
        (bool ok, bytes memory returndata) = token.call(data);
        if (!ok) revert TransferFailed();
        if (returndata.length == 0) {
            // Some tokens return nothing on success; treat a contract with no
            // code as a failure so a mistyped address cannot silently pass.
            if (token.code.length == 0) revert TransferFailed();
            return;
        }
        if (returndata.length != 32 || !abi.decode(returndata, (bool))) revert TransferFailed();
    }
}
