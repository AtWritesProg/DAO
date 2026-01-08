//SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

/**
 * @title BridgeA
 * @notice Chain A bridge contract for locking tokens and unlocking them after burn proof
 * @dev Implements token Locking and Mint bridge pattern with replay protection
 */
abstract contract BridgeA is ReentrancyGuard, Pausable, Ownable {
    using SafeERC20 for IERC20;
    using ECDSA for bytes32;
    using MessageHashUtils for bytes32;

    // ============ State Variables ============

    /// @notice ERC-20 token being bridged
    IERC20 public immutable token;

    /// @notice Authorized relayer address for signature verification
    address public relayer;

    /// @notice Chain ID of the destination chain (Chain B)
    uint256 public immutable destinationChainId;

    /// @notice Nonce counter for lock operations
    uint256 public lockNonce;

    /// @notice Mapping to track processed unlock nonces (prevent replay on unlocks)
    mapping(uint256 => bool) public processedUnlockNonces;

    /// @notice Minimum confirmation blocks before relayer can process
    uint256 public confirmationBlocks;

    // ============== Events ==============

    /**
     * @notice Emitted when tokens are locked on chain A
     * @param user Address of the user locking the tokens
     * @param amount Amount of tokens locked
     * @param nonce Unique identifier for this lock operation
     * @param destinationAddress Address on Chain B to recieve wrapped tokens
     */
    event Locked(
        address indexed user,
        uint256 amount,
        uint256 indexed nonce,
        address indexed destinationAddress
    );

    /**
     * @notice Emitted when tokens are unlocked on Chain A
     * @param user Address receiving the unlocked tokens
     * @param amount Amount of tokens unlocked
     * @param nonce Unique identifier from Chain B operation
     */
    event Unlocked(address indexed user, uint256 amount, uint256 indexed nonce);

    /**
     * @notice Emitted when relayer address is updated
     * @param oldRelayer Previous relayer address
     * @param newRelayer New relayer address
     */
    event RelayerUpdated(
        address indexed oldRelayer,
        address indexed newRelayer
    );

    /**
     * @notice Emitted when confirmation blocks are updated
     * @param oldBlocks Previous Confirmation blocks
     * @param newBlocks New Confirmation blocks
     */
    event ConfirmationBlocksUpdated(uint256 oldBlocks, uint256 newBlocks);

    // ================= Errors ==================
    error InvalidAmount();
    error InvalidAddress();
    error NonceAlreadyProcessed();
    error InvalidSignature();

    // ================= Constructor ===================

    /**
     * @notice Initialize the bridge contract
     * @param _token Address of the ERC-20 token to Bridge
     * @param _relayer Address of the authorized relayer
     * @param _destinationChainId Chain ID of Chain B (Polygon Amoy)
     * @param _confirmationBlocks Number of blocks to wait before processing
     */
    constructor(
        address _token,
        address _relayer,
        uint256 _destinationChainId,
        uint256 _confirmationBlocks
    ) Ownable(msg.sender) {
        if (_token == address(0) || _relayer == address(0)) {
            revert InvalidAddress();
        }

        token = IERC20(_token);
        relayer = _relayer;
        destinationChainId = _destinationChainId;
        confirmationBlocks = _confirmationBlocks;
        lockNonce = 0;
    }

    // =================== External Functions ====================

    /**
     * @notice Locks tokens to bridge them to chain B
     * @param amount Amount of tokens to lock
     * @param destinationAddress Address on Chain B to recieve wrapped tokens
     * @dev Emits Locked Event that relayer listens to
     */
    function lock(
        uint256 amount,
        address destinationAddress
    ) external nonReentrant whenNotPaused {
        if (amount == 0) revert InvalidAmount();
        if (destinationAddress == address(0)) revert InvalidAddress();

        // Increment nonce first ( CEI Pattern)
        uint256 currentNonce = lockNonce++;

        // Transfer tokens from user to bridge (lock them)
        token.safeTransferFrom(msg.sender, address(this), amount);

        // Emit Event for relayer to pick up
        emit Locked(msg.sender, amount, currentNonce, destinationAddress);
    }

    /**
     * @notice Unlock tokens after valid burn proof from Chain B
     * @param user Address to recieve unlocked tokens
     * @param amount Amount of tokens to unlock
     * @param burnNonce Nonce from Chain B burn operation
     * @param signature Relayer's signature proving burn on Chain B
     * @dev Signature format: sign(keccak256(user,amount,burnNonce,sourceChainId))
     */
    function unlock(
        address user,
        uint256 amount,
        uint256 burnNonce,
        bytes memory signature
    ) external nonReentrant whenNotPaused {
        if (user == address(0)) revert InvalidAddress();
        if (amount == 0) revert InvalidAmount();

        // Check if this nonce has already been processed (replay protection)
        if (processedUnlockNonces[burnNonce]) {
            revert NonceAlreadyProcessed();
        }

        // Verify relayer signature
        bytes32 messageHash = keccak256(
            abi.encodePacked(user, amount, burnNonce, destinationChainId)
        );
        bytes32 ethSignedMessageHash = messageHash.toEthSignedMessageHash();
        address signer = ethSignedMessageHash.recover(signature);

        if (signer != relayer) {
            revert InvalidSignature();
        }

        // Mark nonce as processed (prevent replay)
        processedUnlockNonces[burnNonce] = true;

        //Transfer tokens back to user
        token.safeTransfer(user, amount);

        // Emit Unlock event
        emit Unlocked(user, amount, burnNonce);
    }

    // =================== Admin Functions ====================

    /**
     * @notice Update the relayer address
     * @param newRelayer New relayer address
     * @dev only owner can call this
     */
    function setRelayer(address newRelayer) external onlyOwner {
        if (newRelayer == address(0)) revert InvalidAddress();
        address oldRelayer = relayer;
        relayer = newRelayer;
        emit RelayerUpdated(oldRelayer, newRelayer);
    }

    /**
     * @notice Update confirmation blocks requirement
     * @param newConfirmationBlocks New number of confirmation blocks
     * @dev Only owner can call this
     */
    function setConfirmationBlocks(
        uint256 newConfirmationBlocks
    ) external onlyOwner {
        uint256 oldBlocks = confirmationBlocks;
        confirmationBlocks = newConfirmationBlocks;
        emit ConfirmationBlocksUpdated(oldBlocks, newConfirmationBlocks);
    }

    /**
     * @notice Pause the bridge in case of emergency
     * @dev Only owner can call this
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @notice Unpause the bridge
     * @dev Only owner can call this
     */
    function unpause() external onlyOwner {
        _unpause();
    }

    /**
     * @notice Emergency token withdrawal
     * @param amount Amount to withdraw
     * @param recipient Address to recieve tokens
     * @dev Only Owner should be
     */
    function emergencyWithdraw(
        uint256 amount,
        address recipient
    ) external onlyOwner {
        if (recipient == address(0)) revert InvalidAddress();
        token.safeTransfer(recipient, amount);
    }

    // =================== View Function ====================
    /**
     * @notice Get the current lock nonce
     * @return Current nonce value
     */
    function getCurrentLockNonce() external view returns (uint256) {
        return lockNonce;
    }

    /**
     * @notice Check if an unlock nonce has been processed
     * @param nonce Nonce to check
     * @return Boolean indicating if nonce if processed
     */
    function isUnlockNonceProcessed(
        uint256 nonce
    ) external view returns (bool) {
        return processedUnlockNonces[nonce];
    }

    /**
     * @notice Get bridge token balance
     * @return Balance of tokens held by bridge
     */
    function getBridgeBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }
}
