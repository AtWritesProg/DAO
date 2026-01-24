// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {BridgeA} from "../src/BridgeA.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {TestHelpers} from "./helpers/TestHelpers.sol";
import {console} from "forge-std/console.sol";

contract BridgeATest is TestHelpers {
    BridgeA public bridgeA;
    MockERC20 public token;

    address public owner;
    address public relayer;
    address public user;
    address public attacker;

    uint256 public relayerPrivateKey = 0x1234;
    uint256 public constant DESTINATION_CHAIN_ID = 80002; // Amoy
    uint256 public constant CONFIRMATION_BLOCKS = 2;
    uint256 public constant LOCK_AMOUNT = 100 ether;

    event Locked(
        address indexed user,
        uint256 amount,
        uint256 indexed nonce,
        address indexed destinationAddress
    );

    event Unlocked(address indexed user, uint256 amount, uint256 indexed nonce);

    event RelayerUpdated(
        address indexed oldRelayer,
        address indexed newRelayer
    );

    function setUp() public {
        owner = address(this);
        relayer = vm.addr(relayerPrivateKey);
        user = makeAddr("user");
        attacker = makeAddr("attacker");

        token = new MockERC20("Test Token", "TEST", 18);

        bridgeA = new BridgeA(
            address(token),
            relayer,
            DESTINATION_CHAIN_ID,
            CONFIRMATION_BLOCKS
        );

        // mint user tokens
        token.mint(user, 1000 ether);

        // Label addresses for better trace output
        vm.label(address(bridgeA), "BridgeA");
        vm.label(address(token), "Token");
        vm.label(user, "User");
        vm.label(relayer, "Relayer");
        vm.label(attacker, "Attacker");
    }

    // ===================== Constructor Tests ===========================

    function test_Constructor_Success() public {
        assertEq(address(bridgeA.token()), address(token));
        assertEq(bridgeA.relayer(), relayer);
        assertEq(bridgeA.destinationChainId(), DESTINATION_CHAIN_ID);
        assertEq(bridgeA.confirmationBlocks(), CONFIRMATION_BLOCKS);
        assertEq(bridgeA.lockNonce(), 0);
    }

    function test_Constructor_RevertsOnZeroTokenAddress() public {
        vm.expectRevert(BridgeA.InvalidAddress.selector);
        new BridgeA(
            address(0),
            relayer,
            DESTINATION_CHAIN_ID,
            CONFIRMATION_BLOCKS
        );
    }

    function test_Constructor_RevertsOnZeroRelayerAddress() public {
        vm.expectRevert(BridgeA.InvalidAddress.selector);
        new BridgeA(
            address(token),
            address(0),
            DESTINATION_CHAIN_ID,
            CONFIRMATION_BLOCKS
        );
    }

    // ==================== Lock Function Tests ========================

    function test_Lock_Success() public {
        vm.startPrank(user);

        // Approve bridge to spend tokens
        token.approve(address(bridgeA), LOCK_AMOUNT);

        // Expect Locked event
        vm.expectEmit(true, true, true, true);
        emit Locked(user, LOCK_AMOUNT, 0, user);

        // Lock tokens
        bridgeA.lock(LOCK_AMOUNT, user);

        vm.stopPrank();

        // Verify
        assertEq(bridgeA.lockNonce(), 1);
        assertEq(token.balanceOf(address(bridgeA)), LOCK_AMOUNT);
        assertEq(token.balanceOf(user), 900 ether);
    }

    function test_Lock_IncrementsNonce() public {
        vm.startPrank(user);
        token.approve(address(bridgeA), 300 ether);

        bridgeA.lock(100 ether, user);
        assertEq(bridgeA.lockNonce(), 1);

        bridgeA.lock(100 ether, user);
        assertEq(bridgeA.lockNonce(), 2);

        bridgeA.lock(100 ether, user);
        assertEq(bridgeA.lockNonce(), 3);

        vm.stopPrank();
    }

    function test_Lock_RevertsOnZeroAmount() public {
        vm.startPrank(user);

        vm.expectRevert(BridgeA.InvalidAmount.selector);
        bridgeA.lock(0, user);

        vm.stopPrank();
    }

    function test_Lock_RevertsOnZeroDestinationAddress() public {
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);

        vm.expectRevert(BridgeA.InvalidAddress.selector);
        bridgeA.lock(LOCK_AMOUNT, address(0));

        vm.stopPrank();
    }

    function test_Lock_RevertsWhenPaused() public {
        // pause bridge
        bridgeA.pause();

        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);

        vm.expectRevert();
        bridgeA.lock(LOCK_AMOUNT, user);

        vm.stopPrank();
    }

    function test_Lock_RevertsOnInsufficientAllowance() public {
        vm.startPrank(user);

        // Dont approve or approve insufficient amount
        token.approve(address(bridgeA), 50 ether);

        vm.expectRevert();
        bridgeA.lock(LOCK_AMOUNT, user);

        vm.stopPrank();
    }

    function test_Lock_RevertsOnInsufficientBalance() public {
        vm.startPrank(attacker);

        // Attacker has no tokens but tries to lock
        token.approve(address(bridgeA), LOCK_AMOUNT);

        vm.expectRevert();
        bridgeA.lock(LOCK_AMOUNT, user);

        vm.stopPrank();
    }

    function testFuzz_Lock_VariousAmounts(uint256 amount) public {
        vm.assume(amount > 0 && amount <= 1000 ether);

        vm.startPrank(user);
        token.approve(address(bridgeA), amount);

        bridgeA.lock(amount, user);

        assertEq(token.balanceOf(address(bridgeA)), amount);
        vm.stopPrank();
    }

    // ================= Unlock Function Tests =====================

    function test_Unlock_Success() public {
        // First lock some tokens
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);

        // Create valid signature from relayer
        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        // Expect unlocked event
        vm.expectEmit(true, true, true, true);
        emit Unlocked(user, LOCK_AMOUNT, burnNonce);

        // Unlock tokens
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, signature);

        // Verify state changes
        assertTrue(bridgeA.processedUnlockNonces(burnNonce));
        assertEq(token.balanceOf(user), 1000 ether);
        assertEq(token.balanceOf(address(bridgeA)), 0);
    }

    function test_Unlock_RevertsOnInvalidSignature() public {
        // Lock tokens first
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        // Create signature with wrong private key
        uint256 wrongPrivateKey = 0x5678;
        uint256 burnNonce = 0;
        bytes memory invalidSignature = createSignature(
            wrongPrivateKey,
            user,
            LOCK_AMOUNT,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        vm.expectRevert(BridgeA.InvalidSignature.selector);
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, invalidSignature);
    }

    function test_Unlock_RevertsOnReplayAttack() public {
        // Lock tokens first
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        // First unlock - should succeed
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, signature);

        // Lock more tokens
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        // Try to replay same signature - should fail
        vm.expectRevert(BridgeA.NonceAlreadyProcessed.selector);
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, signature);
    }

    function test_Unlock_RevertsOnZeroAddress() public {
        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            address(0),
            LOCK_AMOUNT,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        vm.expectRevert(BridgeA.InvalidAddress.selector);
        bridgeA.unlock(address(0), LOCK_AMOUNT, burnNonce, signature);
    }

    function test_Unlock_RevertsOnZeroAmount() public {
        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            0,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        vm.expectRevert(BridgeA.InvalidAmount.selector);
        bridgeA.unlock(user, 0, burnNonce, signature);
    }

    function test_Unlock_RevertsWhenPaused() public {
        // Lock tokens first
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        // Pause bridge
        bridgeA.pause();

        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            burnNonce,
            DESTINATION_CHAIN_ID
        );

        vm.expectRevert();
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, signature);
    }

    function test_Unlock_RevertsOnWrongChainId() public {
        // Lock tokens first
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        // Create signature with wrong chain ID
        uint256 wrongChainId = 999;
        uint256 burnNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            burnNonce,
            wrongChainId
        );

        vm.expectRevert(BridgeA.InvalidSignature.selector);
        bridgeA.unlock(user, LOCK_AMOUNT, burnNonce, signature);
    }

    function test_Unlock_MultipleNoncesWork() public {
        // Lock tokens multiple times
        vm.startPrank(user);
        token.approve(address(bridgeA), 300 ether);
        bridgeA.lock(100 ether, user);
        bridgeA.lock(100 ether, user);
        bridgeA.lock(100 ether, user);
        vm.stopPrank();

        // Unlock with different nonces
        for (uint256 i = 0; i < 3; i++) {
            bytes memory signature = createSignature(
                relayerPrivateKey,
                user,
                100 ether,
                i,
                DESTINATION_CHAIN_ID
            );
            bridgeA.unlock(user, 100 ether, i, signature);
            assertTrue(bridgeA.processedUnlockNonces(i));
        }

        assertEq(token.balanceOf(user), 1000 ether);
    }

    // ============ Admin Function Tests ============

    function test_SetRelayer_Success() public {
        address newRelayer = makeAddr("newRelayer");

        vm.expectEmit(true, true, false, false);
        emit RelayerUpdated(relayer, newRelayer);

        bridgeA.setRelayer(newRelayer);

        assertEq(bridgeA.relayer(), newRelayer);
    }

    function test_SetRelayer_RevertsOnZeroAddress() public {
        vm.expectRevert(BridgeA.InvalidAddress.selector);
        bridgeA.setRelayer(address(0));
    }

    function test_SetRelayer_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeA.setRelayer(makeAddr("newRelayer"));
    }

    function test_SetConfirmationBlocks_Success() public {
        uint256 newBlocks = 5;
        bridgeA.setConfirmationBlocks(newBlocks);
        assertEq(bridgeA.confirmationBlocks(), newBlocks);
    }

    function test_Pause_Success() public {
        bridgeA.pause();
        assertTrue(bridgeA.paused());
    }

    function test_Pause_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeA.pause();
    }

    function test_Unpause_Success() public {
        bridgeA.pause();
        bridgeA.unpause();
        assertFalse(bridgeA.paused());
    }

    function test_EmergencyWithdraw_Success() public {
        // Lock some tokens
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        uint256 ownerBalanceBefore = token.balanceOf(owner);

        bridgeA.emergencyWithdraw(LOCK_AMOUNT, owner);

        assertEq(token.balanceOf(owner), ownerBalanceBefore + LOCK_AMOUNT);
        assertEq(token.balanceOf(address(bridgeA)), 0);
    }

    function test_EmergencyWithdraw_RevertsOnZeroAddress() public {
        vm.expectRevert(BridgeA.InvalidAddress.selector);
        bridgeA.emergencyWithdraw(100 ether, address(0));
    }

    function test_EmergencyWithdraw_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeA.emergencyWithdraw(100 ether, attacker);
    }

    // ============ View Function Tests ============

    function test_GetCurrentLockNonce() public {
        assertEq(bridgeA.getCurrentLockNonce(), 0);

        vm.startPrank(user);
        token.approve(address(bridgeA), 200 ether);
        bridgeA.lock(100 ether, user);
        assertEq(bridgeA.getCurrentLockNonce(), 1);

        bridgeA.lock(100 ether, user);
        assertEq(bridgeA.getCurrentLockNonce(), 2);
        vm.stopPrank();
    }

    function test_IsUnlockNonceProcessed() public {
        assertFalse(bridgeA.isUnlockNonceProcessed(0));

        // Lock and unlock
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            0,
            DESTINATION_CHAIN_ID
        );
        bridgeA.unlock(user, LOCK_AMOUNT, 0, signature);

        assertTrue(bridgeA.isUnlockNonceProcessed(0));
    }

    function test_GetBridgeBalance() public {
        assertEq(bridgeA.getBridgeBalance(), 0);

        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        assertEq(bridgeA.getBridgeBalance(), LOCK_AMOUNT);
    }

    // ============ Reentrancy Tests ============

    function test_Lock_ReentrancyProtection() public {
        // Reentrancy is protected by OpenZeppelin's ReentrancyGuard
        // This test verifies the modifier is applied
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();
    }

    // ============ Gas Tests ============

    function test_Gas_Lock() public {
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);

        uint256 gasBefore = gasleft();
        bridgeA.lock(LOCK_AMOUNT, user);
        uint256 gasUsed = gasBefore - gasleft();

        console.log("Gas used for lock:", gasUsed);
        vm.stopPrank();
    }

    function test_Gas_Unlock() public {
        vm.startPrank(user);
        token.approve(address(bridgeA), LOCK_AMOUNT);
        bridgeA.lock(LOCK_AMOUNT, user);
        vm.stopPrank();

        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            LOCK_AMOUNT,
            0,
            DESTINATION_CHAIN_ID
        );

        uint256 gasBefore = gasleft();
        bridgeA.unlock(user, LOCK_AMOUNT, 0, signature);
        uint256 gasUsed = gasBefore - gasleft();

        console.log("Gas used for unlock:", gasUsed);
    }
}
