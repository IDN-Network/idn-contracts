// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title MerkleProof
/// @notice Verifies Merkle inclusion proofs for allowlists and airdrop claims.
/// @dev Pairs are hashed in sorted order, so proofs need no left/right flags.
///      Callers should double-hash leaf data to avoid second-preimage attacks
///      against internal nodes.
library MerkleProof {
    /// @notice Returns true if `leaf` belongs to the tree rooted at `root`.
    function verify(bytes32[] memory proof, bytes32 root, bytes32 leaf) internal pure returns (bool) {
        return processProof(proof, leaf) == root;
    }

    /// @notice Computes the root obtained by applying `proof` to `leaf`.
    function processProof(bytes32[] memory proof, bytes32 leaf) internal pure returns (bytes32) {
        bytes32 computed = leaf;
        for (uint256 i = 0; i < proof.length; i++) {
            computed = hashPair(computed, proof[i]);
        }
        return computed;
    }

    /// @notice Order-independent hash of two nodes.
    function hashPair(bytes32 a, bytes32 b) internal pure returns (bytes32) {
        return a < b ? keccak256(abi.encodePacked(a, b)) : keccak256(abi.encodePacked(b, a));
    }
}
