// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AccessControl} from "../utils/AccessControl.sol";

/// @dev Test harness exposing a MINTER_ROLE gated action.
contract AccessControlMock is AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    uint256 public mintCount;

    constructor(address admin) AccessControl(admin) {}

    function mint() external onlyRole(MINTER_ROLE) {
        mintCount += 1;
    }
}
