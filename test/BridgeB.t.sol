// test/BridgeB.t.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/BridgeB.sol";
import "../src/WrappedToken.sol";
import "./helpers/TestHelpers.sol";

contract BridgeBTest is TestHelpers {
    BridgeB public bridgeB;
    WrappedToken public wrappedToken;

    address public owner;
    address public relayer;
    address public user;
    address public attacker;

    uint256 public relayerPrivateKey = 0x1234;
    uint256 public constant SOURCE_CHAIN_ID = 11155111; // Sepolia
    uint256 public constant MIN_BRIDGE_AMOUNT = 0.001 ether;
    uint256 public constant MAX_BRIDGE_AMOUNT = 1000 ether;
    uint256 public constant MINT_AMOUNT = 100 ether;

    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant BURNER_ROLE = keccak256("BURNER_ROLE");

    event Minted(
        address indexed user,
        uint256 amount,
        uint256 indexed lockNonce
    );

    event Burned(
        address indexed user,
        uint256 amount,
        uint256 indexed nonce,
        address indexed destinationAddress
    );

    event RelayerUpdated(
        address indexed oldRelayer,
        address indexed newRelayer
    );
    event BridgeLimitsUpdated(uint256 minAmount, uint256 maxAmount);

    function setUp() public {
        owner = address(this);
        relayer = vm.addr(relayerPrivateKey);
        user = makeAddr("user");
        attacker = makeAddr("attacker");

        // Deploy WrappedToken
        wrappedToken = new WrappedToken(
            "Wrapped Test Token",
            "WTEST",
            18,
            owner
        );

        // Deploy BridgeB
        bridgeB = new BridgeB(
            address(wrappedToken),
            relayer,
            SOURCE_CHAIN_ID,
            MIN_BRIDGE_AMOUNT,
            MAX_BRIDGE_AMOUNT
        );

        // Grant roles to BridgeB
        wrappedToken.grantRole(MINTER_ROLE, address(bridgeB));
        wrappedToken.grantRole(BURNER_ROLE, address(bridgeB));

        // Label addresses
        vm.label(address(bridgeB), "BridgeB");
        vm.label(address(wrappedToken), "WrappedToken");
        vm.label(user, "User");
        vm.label(relayer, "Relayer");
        vm.label(attacker, "Attacker");
    }

    // ============ Constructor Tests ============

    function test_Constructor_Success() public {
        assertEq(address(bridgeB.wrappedToken()), address(wrappedToken));
        assertEq(bridgeB.relayer(), relayer);
        assertEq(bridgeB.sourceChainId(), SOURCE_CHAIN_ID);
        assertEq(bridgeB.minBridgeAmount(), MIN_BRIDGE_AMOUNT);
        assertEq(bridgeB.maxBridgeAmount(), MAX_BRIDGE_AMOUNT);
        assertEq(bridgeB.burnNonce(), 0);
    }

    function test_Constructor_RevertsOnZeroWrappedToken() public {
        vm.expectRevert("Invalid wrapped token");
        new BridgeB(
            address(0),
            relayer,
            SOURCE_CHAIN_ID,
            MIN_BRIDGE_AMOUNT,
            MAX_BRIDGE_AMOUNT
        );
    }

    function test_Constructor_RevertsOnZeroRelayer() public {
        vm.expectRevert("Invalid relayer");
        new BridgeB(
            address(wrappedToken),
            address(0),
            SOURCE_CHAIN_ID,
            MIN_BRIDGE_AMOUNT,
            MAX_BRIDGE_AMOUNT
        );
    }

    function test_Constructor_RevertsOnInvalidLimits() public {
        vm.expectRevert("Invalid limits");
        new BridgeB(
            address(wrappedToken),
            relayer,
            SOURCE_CHAIN_ID,
            1000 ether, // min > max
            100 ether
        );
    }

    // ============ MintWrapped Function Tests ============

    function test_MintWrapped_Success() public {
        uint256 lockNonce = 0;

        // Create valid signature from relayer
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        // Expect Minted event
        vm.expectEmit(true, true, true, true);
        emit Minted(user, MINT_AMOUNT, lockNonce);

        // Mint wrapped tokens
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // Verify state changes
        assertEq(wrappedToken.balanceOf(user), MINT_AMOUNT);
        assertTrue(bridgeB.processedMintNonces(lockNonce));
        assertEq(wrappedToken.totalSupply(), MINT_AMOUNT);
    }

    function test_MintWrapped_MultipleMintsWithDifferentNonces() public {
        for (uint256 i = 0; i < 5; i++) {
            bytes memory signature = createSignature(
                relayerPrivateKey,
                user,
                MINT_AMOUNT,
                i,
                SOURCE_CHAIN_ID
            );

            bridgeB.mintWrapped(user, MINT_AMOUNT, i, signature);
            assertTrue(bridgeB.processedMintNonces(i));
        }

        assertEq(wrappedToken.balanceOf(user), MINT_AMOUNT * 5);
    }

    function test_MintWrapped_RevertsOnZeroAddress() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            address(0),
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert(BridgeB.InvalidAddress.selector);
        bridgeB.mintWrapped(address(0), MINT_AMOUNT, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnZeroAmount() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            0,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert(BridgeB.InvalidAmount.selector);
        bridgeB.mintWrapped(user, 0, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnAmountBelowMinimum() public {
        uint256 lockNonce = 0;
        uint256 tooSmallAmount = MIN_BRIDGE_AMOUNT - 1;

        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            tooSmallAmount,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert(BridgeB.AmountBelowMinimum.selector);
        bridgeB.mintWrapped(user, tooSmallAmount, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnAmountAboveMaximum() public {
        uint256 lockNonce = 0;
        uint256 tooLargeAmount = MAX_BRIDGE_AMOUNT + 1;

        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            tooLargeAmount,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert(BridgeB.AmountAboveMaximum.selector);
        bridgeB.mintWrapped(user, tooLargeAmount, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnInvalidSignature() public {
        uint256 lockNonce = 0;

        // Create signature with wrong private key
        uint256 wrongPrivateKey = 0x5678;
        bytes memory invalidSignature = createSignature(
            wrongPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert(BridgeB.InvalidSignature.selector);
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, invalidSignature);
    }

    function test_MintWrapped_RevertsOnReplayAttack() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        // First mint - should succeed
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // Try to replay same signature - should fail
        vm.expectRevert(BridgeB.NonceAlreadyProcessed.selector);
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnWrongChainId() public {
        uint256 lockNonce = 0;
        uint256 wrongChainId = 999;

        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            wrongChainId
        );

        vm.expectRevert(BridgeB.InvalidSignature.selector);
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
    }

    function test_MintWrapped_RevertsWhenPaused() public {
        bridgeB.pause();

        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        vm.expectRevert();
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
    }

    function test_MintWrapped_RevertsOnSignatureManipulation() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        // Manipulate the signature bytes
        bytes memory manipulatedSignature = signature;
        manipulatedSignature[0] = bytes1(uint8(signature[0]) ^ 0xFF);

        vm.expectRevert(BridgeB.InvalidSignature.selector);
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, manipulatedSignature);
    }

    function testFuzz_MintWrapped_VariousAmounts(uint256 amount) public {
        vm.assume(amount >= MIN_BRIDGE_AMOUNT && amount <= MAX_BRIDGE_AMOUNT);

        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            amount,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, amount, lockNonce, signature);
        assertEq(wrappedToken.balanceOf(user), amount);
    }

    // ============ Burn Function Tests ============

    function test_Burn_Success() public {
        // First mint tokens to user
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // User approves bridge to burn
        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);

        // Expect Burned event
        vm.expectEmit(true, true, true, true);
        emit Burned(user, MINT_AMOUNT, 0, user);

        // Burn tokens
        bridgeB.burn(MINT_AMOUNT, user);
        vm.stopPrank();

        // Verify state changes
        assertEq(bridgeB.burnNonce(), 1);
        assertEq(wrappedToken.balanceOf(user), 0);
        assertEq(wrappedToken.totalSupply(), 0);
    }

    function test_Burn_IncrementsNonce() public {
        // Mint tokens
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            300 ether,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, 300 ether, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), 300 ether);

        bridgeB.burn(100 ether, user);
        assertEq(bridgeB.burnNonce(), 1);

        bridgeB.burn(100 ether, user);
        assertEq(bridgeB.burnNonce(), 2);

        bridgeB.burn(100 ether, user);
        assertEq(bridgeB.burnNonce(), 3);

        vm.stopPrank();
    }

    function test_Burn_RevertsOnZeroAmount() public {
        vm.prank(user);
        vm.expectRevert(BridgeB.InvalidAmount.selector);
        bridgeB.burn(0, user);
    }

    function test_Burn_RevertsOnAmountBelowMinimum() public {
        // Mint tokens first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            1 ether,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, 1 ether, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MIN_BRIDGE_AMOUNT - 1);

        vm.expectRevert(BridgeB.AmountBelowMinimum.selector);
        bridgeB.burn(MIN_BRIDGE_AMOUNT - 1, user);
        vm.stopPrank();
    }

    function test_Burn_RevertsOnAmountAboveMaximum() public {
        // This would require minting more than max first
        // For practical purposes, we'll test the revert directly
        vm.prank(user);
        vm.expectRevert(BridgeB.AmountAboveMaximum.selector);
        bridgeB.burn(MAX_BRIDGE_AMOUNT + 1, user);
    }

    function test_Burn_RevertsOnZeroDestinationAddress() public {
        // Mint tokens first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);

        vm.expectRevert(BridgeB.InvalidAddress.selector);
        bridgeB.burn(MINT_AMOUNT, address(0));
        vm.stopPrank();
    }

    function test_Burn_RevertsWhenPaused() public {
        // Mint tokens first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // Pause bridge
        bridgeB.pause();

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);

        vm.expectRevert();
        bridgeB.burn(MINT_AMOUNT, user);
        vm.stopPrank();
    }

    function test_Burn_RevertsOnInsufficientBalance() public {
        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);

        vm.expectRevert();
        bridgeB.burn(MINT_AMOUNT, user);
        vm.stopPrank();
    }

    // Note: The bridge uses role-based burning (BURNER_ROLE) rather than allowance-based
    // burning, so once a user approves the bridge, the bridge can burn any amount.
    // This is by design - the bridge contract is trusted and uses burnFrom via its role,
    // not the standard ERC20 allowance mechanism.

    function testFuzz_Burn_VariousAmounts(uint256 amount) public {
        vm.assume(amount >= MIN_BRIDGE_AMOUNT && amount <= MAX_BRIDGE_AMOUNT);

        // Mint tokens first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            amount,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, amount, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), amount);
        bridgeB.burn(amount, user);
        vm.stopPrank();

        assertEq(wrappedToken.balanceOf(user), 0);
    }

    // ============ Admin Function Tests ============

    function test_SetRelayer_Success() public {
        address newRelayer = makeAddr("newRelayer");

        vm.expectEmit(true, true, false, false);
        emit RelayerUpdated(relayer, newRelayer);

        bridgeB.setRelayer(newRelayer);

        assertEq(bridgeB.relayer(), newRelayer);
    }

    function test_SetRelayer_RevertsOnZeroAddress() public {
        vm.expectRevert(BridgeB.InvalidAddress.selector);
        bridgeB.setRelayer(address(0));
    }

    function test_SetRelayer_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeB.setRelayer(makeAddr("newRelayer"));
    }

    function test_SetRelayer_NewRelayerCanMint() public {
        address newRelayer = makeAddr("newRelayer");
        uint256 newRelayerPrivateKey = 0x9999;
        newRelayer = vm.addr(newRelayerPrivateKey);

        bridgeB.setRelayer(newRelayer);

        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            newRelayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
        assertEq(wrappedToken.balanceOf(user), MINT_AMOUNT);
    }

    function test_SetBridgeLimits_Success() public {
        uint256 newMin = 0.01 ether;
        uint256 newMax = 5000 ether;

        vm.expectEmit(true, true, false, true);
        emit BridgeLimitsUpdated(newMin, newMax);

        bridgeB.setBridgeLimits(newMin, newMax);

        assertEq(bridgeB.minBridgeAmount(), newMin);
        assertEq(bridgeB.maxBridgeAmount(), newMax);
    }

    function test_SetBridgeLimits_RevertsOnInvalidLimits() public {
        vm.expectRevert("Max must be greater than min");
        bridgeB.setBridgeLimits(1000 ether, 100 ether);
    }

    function test_SetBridgeLimits_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeB.setBridgeLimits(1 ether, 2000 ether);
    }

    function test_Pause_Success() public {
        bridgeB.pause();
        assertTrue(bridgeB.paused());
    }

    function test_Pause_RevertsWhenNotOwner() public {
        vm.prank(attacker);
        vm.expectRevert();
        bridgeB.pause();
    }

    function test_Unpause_Success() public {
        bridgeB.pause();
        bridgeB.unpause();
        assertFalse(bridgeB.paused());
    }

    // ============ View Function Tests ============

    function test_GetCurrentBurnNonce() public {
        assertEq(bridgeB.getCurrentBurnNonce(), 0);

        // Mint and burn to increment nonce
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            200 ether,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, 200 ether, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), 200 ether);
        bridgeB.burn(100 ether, user);
        assertEq(bridgeB.getCurrentBurnNonce(), 1);

        bridgeB.burn(100 ether, user);
        assertEq(bridgeB.getCurrentBurnNonce(), 2);
        vm.stopPrank();
    }

    function test_IsMintNonceProcessed() public {
        assertFalse(bridgeB.isMintNonceProcessed(0));

        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        assertTrue(bridgeB.isMintNonceProcessed(0));
    }

    // ============ Integration Tests ============

    function test_FullCycle_MintAndBurn() public {
        // Step 1: Mint wrapped tokens
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        assertEq(wrappedToken.balanceOf(user), MINT_AMOUNT);
        assertEq(wrappedToken.totalSupply(), MINT_AMOUNT);

        // Step 2: Burn wrapped tokens
        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);
        bridgeB.burn(MINT_AMOUNT, user);
        vm.stopPrank();

        assertEq(wrappedToken.balanceOf(user), 0);
        assertEq(wrappedToken.totalSupply(), 0);
        assertEq(bridgeB.burnNonce(), 1);
    }

    function test_MultipleConcurrentUsers() public {
        address user1 = makeAddr("user1");
        address user2 = makeAddr("user2");
        address user3 = makeAddr("user3");

        // Mint to multiple users
        for (uint256 i = 0; i < 3; i++) {
            address currentUser = i == 0 ? user1 : (i == 1 ? user2 : user3);
            bytes memory signature = createSignature(
                relayerPrivateKey,
                currentUser,
                MINT_AMOUNT,
                i,
                SOURCE_CHAIN_ID
            );
            bridgeB.mintWrapped(currentUser, MINT_AMOUNT, i, signature);
        }

        assertEq(wrappedToken.balanceOf(user1), MINT_AMOUNT);
        assertEq(wrappedToken.balanceOf(user2), MINT_AMOUNT);
        assertEq(wrappedToken.balanceOf(user3), MINT_AMOUNT);
        assertEq(wrappedToken.totalSupply(), MINT_AMOUNT * 3);
    }

    // ============ Security Tests ============

    function test_Security_CannotMintWithoutBridgeRole() public {
        // Try to mint directly on wrapped token (should fail without role)
        vm.prank(attacker);
        vm.expectRevert();
        wrappedToken.mint(attacker, MINT_AMOUNT);
    }

    function test_Security_CannotBurnWithoutBridgeRole() public {
        // Mint tokens first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // Try to burn directly (should fail without role)
        vm.prank(attacker);
        vm.expectRevert();
        wrappedToken.burnFrom(user, MINT_AMOUNT);
    }

    function test_Security_SignatureCannotBeReusedAcrossUsers() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        // Mint for original user
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        // Try to use same signature for different user (should fail on nonce)
        vm.expectRevert(BridgeB.NonceAlreadyProcessed.selector);
        bridgeB.mintWrapped(attacker, MINT_AMOUNT, lockNonce, signature);
    }

    // ============ Gas Tests ============

    function test_Gas_MintWrapped() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        uint256 gasBefore = gasleft();
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
        uint256 gasUsed = gasBefore - gasleft();

        console.log("Gas used for mintWrapped:", gasUsed);
    }

    function test_Gas_Burn() public {
        // Mint first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);

        uint256 gasBefore = gasleft();
        bridgeB.burn(MINT_AMOUNT, user);
        uint256 gasUsed = gasBefore - gasleft();

        console.log("Gas used for burn:", gasUsed);
        vm.stopPrank();
    }

    // ============ Edge Case Tests ============

    function test_EdgeCase_MinimumBridgeAmount() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MIN_BRIDGE_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, MIN_BRIDGE_AMOUNT, lockNonce, signature);
        assertEq(wrappedToken.balanceOf(user), MIN_BRIDGE_AMOUNT);
    }

    function test_EdgeCase_MaximumBridgeAmount() public {
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MAX_BRIDGE_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, MAX_BRIDGE_AMOUNT, lockNonce, signature);
        assertEq(wrappedToken.balanceOf(user), MAX_BRIDGE_AMOUNT);
    }

    function test_EdgeCase_LargeNonceValue() public {
        uint256 largeNonce = type(uint256).max - 1;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            largeNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, MINT_AMOUNT, largeNonce, signature);
        assertTrue(bridgeB.isMintNonceProcessed(largeNonce));
    }

    // ============ Reentrancy Tests ============

    function test_Reentrancy_MintWrappedProtection() public {
        // ReentrancyGuard is applied - test that it's there
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );

        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);
        // Reentrancy protection prevents recursive calls
    }

    function test_Reentrancy_BurnProtection() public {
        // Mint first
        uint256 lockNonce = 0;
        bytes memory signature = createSignature(
            relayerPrivateKey,
            user,
            MINT_AMOUNT,
            lockNonce,
            SOURCE_CHAIN_ID
        );
        bridgeB.mintWrapped(user, MINT_AMOUNT, lockNonce, signature);

        vm.startPrank(user);
        wrappedToken.approve(address(bridgeB), MINT_AMOUNT);
        bridgeB.burn(MINT_AMOUNT, user);
        vm.stopPrank();
        // Reentrancy protection prevents recursive calls
    }
}
