// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";

contract TestHelpers is Test {
    function createSignature(
        uint256 privateKey,
        address user,
        uint256 amount,
        uint256 nonce,
        uint256 chainId
    ) internal pure returns (bytes memory) {
        bytes32 messageHash = keccak256(
            abi.encodePacked(user, amount, nonce, chainId)
        );
        bytes32 ethSignedMessageHash = keccak256(
            abi.encodePacked("\x19Ethereum Signed Message:\n32", messageHash)
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(
            privateKey,
            ethSignedMessageHash
        );
        return abi.encodePacked(r, s, v);
    }

    function mineBlocks(uint256 numBlocks) internal {
        vm.roll(block.number + numBlocks);
    }

    function skipTime(uint256 numSeconds) internal {
        vm.warp(block.timestamp + numSeconds);
    }
}
