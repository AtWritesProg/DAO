//SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

interface IWrappedToken {
    function mint(address to, uint256 amount) external;

    function burnFrom(address from, uint256 amount) external;

    function decimals() external view returns (uint8);
}

/**
 * @title BridgeB
 * @notice Chain B bridge contract for minting wrapped tokens and burning for unlock
 * @dev Implements Lock & Mint bridge pattern with signature verification
 */

abstract contract BridgeB is ReentrancyGuard, Pausable, Ownable {
    using ECDSA for bytes32;
    using MessageHashUtils for bytes32;

    // =================== State Variables ======================

    /// @notice Wrapped token contract
    IWrappedToken public immutable wrappedToken;

    /// @notice Authorized relayer address for signature verification
    address public relayer;

    /// @notice Chain ID of the source chain ( Chain A - Ethereum Sepolia)
    uint256 public immutable sourceChainId;

    /// @notice Nonce counter for burn operations
    uint256 public burnNonce;

    /// @notice Mapping to track processed mint nonces (prevents replay on mints)
    mapping(uint256 => bool) public processedMintNonces;

    /// @notice Minimum amount that can be bridged (prevents dust attacks)
    uint256 public minBridgeAmount;

    /// @notice Maximum amount that can be bridged in single transaction
    uint256 public maxBridgeAmount;

    // ============ Events ============

    /**
     * @notice Emitted when wrapped tokens are minted on Chain B
     * @param user Address receiving wrapped tokens
     * @param amount Amount of tokens minted
     * @param lockNonce Nonce from Chain A lock operation
     */
    event Minted(
        address indexed user,
        uint256 amount,
        uint256 indexed lockNonce
    );

    /**
     * @notice Emitted when wrapped tokens are burned on Chain B
     * @param user Address whose tokens are burned
     * @param amount Amount of tokens burned
     * @param nonce Unique identifier for this burn operation
     * @param destinationAddress Address on Chain A to receive unlocked tokens
     */
    event Burned(
        address indexed user,
        uint256 amount,
        uint256 indexed nonce,
        address indexed destinationAddress
    );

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
     * @notice Emitted when bridge limits are updated
     * @param minAmount New minimum bridge amount
     * @param maxAmount New maximum bridge amount
     */
    event BridgeLimitsUpdated(uint256 minAmount, uint256 maxAmount);

    // ============ Errors ============

    error InvalidAmount();
    error InvalidAddress();
    error InvalidSignature();
    error NonceAlreadyProcessed();
    error AmountBelowMinimum();
    error AmountAboveMaximum();

    //================== Constructor ======================

    /**
     * @notice Initialize the bridge contract
     * @param _wrappedToken Address of the wrapped token contract
     * @param _relayer Address of the authorized relayer
     * @param _sourceChainId Chain Id of chain A(Eth Sepolia)
     * @param _minBridgeAmount Minimum amount that can be bridged
     * @param _maxBridgeAmount Maximum amount that can be bridged
     */
    constructor(
        address _wrappedToken,
        address _relayer,
        uint256 _sourceChainId,
        uint256 _minBridgeAmount,
        uint256 _maxBridgeAmount
    ) Ownable(msg.sender) {
        require(_wrappedToken != address(0), "Invalid wrapped token");
        require(_relayer != address(0), "Invalid relayer");
        require(_maxBridgeAmount > _minBridgeAmount, "Invalid limits");

        wrappedToken = IWrappedToken(_wrappedToken);
        relayer = _relayer;
        sourceChainId = _sourceChainId;
        minBridgeAmount = _minBridgeAmount;
        maxBridgeAmount = _maxBridgeAmount;
        burnNonce = 0;
    }

    // =================== External Functions ======================
    /**
     * @notice Mint wrapped tokens after verifying lock proof from Chain A
     * @param user Address to receive wrapped tokens
     * @param amount Amount of tokens to mint
     * @param lockNonce Nonce from Chain A lock operation
     * @param signature Relayer's signature proving lock on chain A
     * @dev Signature format: sign(keccak256(user, amount, lockNonce, sourceChainId))
     */
    function mintWrapped(
        address user,
        uint256 amount,
        uint256 lockNonce,
        bytes memory signature
    ) external nonReentrant whenNotPaused {
        if (user == address(0)) revert InvalidAddress();
        if (amount == 0) revert InvalidAmount();
        if (amount < minBridgeAmount) revert AmountBelowMinimum();
        if (amount > maxBridgeAmount) revert AmountAboveMaximum();

        // Check if this nonce has already been processed (replay protection)
        if (processedMintNonces[lockNonce]) {
            revert NonceAlreadyProcessed();
        }

        // Verify relayer signature
        bytes32 messageHash = keccak256(
            abi.encodePacked(user, amount, lockNonce, sourceChainId)
        );
        bytes32 ethSignedMessageHash = messageHash.toEthSignedMessageHash();
        address signer = ethSignedMessageHash.recover(signature);

        if (signer != relayer) {
            revert InvalidSignature();
        }

        // Mark nonce as processed (prevent replay)
        processedMintNonces[lockNonce] = true;

        // Mint wrapped tokens to user
        wrappedToken.mint(user, amount);

        // Emit mint event
        emit Minted(user, amount, lockNonce);
    }

    /**
     * @notice Burn wrapped token to unlock original tokens on Chain A
     * @param amount Amount of tokens to burn
     * @param destinationAddress Address on Chain A to receive unlocked tokens
     * @dev Emits burned event that relayer listens to
     */
    function burn(
        uint256 amount,
        address destinationAddress
    ) external nonReentrant whenNotPaused {
        if (amount == 0) revert InvalidAmount();
        if (amount < minBridgeAmount) revert AmountBelowMinimum();
        if (amount > maxBridgeAmount) revert AmountAboveMaximum();
        if (destinationAddress == address(0)) revert InvalidAddress();

        // Increment nonce first ( CEI pattern )
        uint256 currentNonce = burnNonce++;

        // Burn wrapped tokens from user
        wrappedToken.burnFrom(msg.sender, amount);

        // Emit event for relayer to pick up
        emit Burned(msg.sender, amount, currentNonce, destinationAddress);
    }

    // ===================== Admin Functions ========================
    /**
     * @notice Update the relayer address
     * @param newRelayer New relayer address
     * @dev Only owner can call this
     */
    function setRelayer(address newRelayer) external onlyOwner {
        if (newRelayer == address(0)) revert InvalidAddress();
        address oldRelayer = relayer;
        relayer = newRelayer;
        emit RelayerUpdated(oldRelayer, newRelayer);
    }

    /**
     * @notice Update bridge amount limits
     * @param _minBridgeAmount New minimum bridge amount
     * @param _maxBridgeAmount New maximum bridge amount
     * @dev Only owner can call this
     */
    function setBridgeLimits(
        uint256 _minBridgeAmount,
        uint256 _maxBridgeAmount
    ) external onlyOwner {
        require(
            _maxBridgeAmount > _minBridgeAmount,
            "Max must be greater than min"
        );
        minBridgeAmount = _minBridgeAmount;
        maxBridgeAmount = _maxBridgeAmount;
        emit BridgeLimitsUpdated(_minBridgeAmount, _maxBridgeAmount);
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

    // ============ View Functions ============

    /**
     * @notice Get the current burn nonce
     * @return Current nonce value
     */
    function getCurrentBurnNonce() external view returns (uint256) {
        return burnNonce;
    }

    /**
     * @notice Check if a mint nonce has been processed
     * @param nonce Nonce to check
     * @return Boolean indicating if nonce is processed
     */
    function isMintNonceProcessed(uint256 nonce) external view returns (bool) {
        return processedMintNonces[nonce];
    }
}
