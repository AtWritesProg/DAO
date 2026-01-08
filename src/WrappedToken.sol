//SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Burnable} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title WrappedToken
 * @notice ERC-20 wrapped token on Chain B (Polygon Amoy)
 * @dev Only BridgeB contract can mint/burn tokens
 */
abstract contract WrappedToken is
    ERC20,
    ERC20Burnable,
    Pausable,
    AccessControl
{
    // ==================== Roles ==========================

    /// @notice Role identifier for minting tokens
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /// @notice Role identifier for burning tokens
    bytes32 public constant BURNER_ROLE = keccak256("BURNER_ROLE");

    /// @notice Role identifier for pausing
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    // ============ State Variables ============

    /// @notice Number of decimals (should match original token)
    uint8 private immutable _decimals;

    // ================= Events =======================

    /**
     * @notice Emitted when tokens are minted
     * @param to Address receiving minted tokens
     * @param amount Amount of tokens minted
     * @param minter Address that initialed the mint
     */
    event TokensMinted(
        address indexed to,
        uint256 amount,
        address indexed minter
    );

    /**
     * @notice Emitted when tokens are burned
     * @param from Address whose tokens are burned
     * @param amount Amount of tokens burned
     * @param burner Address that initiated the burn
     */
    event TokensBurned(
        address indexed from,
        uint256 amount,
        address indexed burner
    );

    // ====================== Constructor =========================

    /**
     * @notice Initialize the wrapped token
     * @param name_ Token name (e.g wrapped token)
     * @param symbol_ Token symbol ("WTOKEN")
     * @param decimals_ token decimal
     * @param admin Address that will have admin role
     */

    constructor(
        string memory name_,
        string memory symbol_,
        uint8 decimals_,
        address admin
    ) ERC20(name_, symbol_) {
        require(admin != address(0), "Invalid admin address");

        _decimals = decimals_;

        // Grant roles to admin
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);

        // Note: MINTER_ROLE and BURNER_ROLE will be granted to BridgeB after deployment
    }

    // ============ External Functions ============

    /**
     * @notice Mint new Wrapped tokens
     * @param to Address to recieve minted tokens
     * @param amount Amount of tokens to mint
     * @dev Can only be called by addresses with MINTER_ROLE(BridgeB)
     */
    function mint(
        address to,
        uint256 amount
    ) external onlyRole(MINTER_ROLE) whenNotPaused {
        require(to != address(0), "Cannot mint to zero address");
        require(amount > 0, "Cannot mint zero amount");

        _mint(to, amount);
        emit TokensMinted(to, amount, msg.sender);
    }

    /**
     * @notice Burn wrapped tokens
     * @param from Address whose tokens to burn
     * @param amount Amount of tokens to burn
     * @dev Can only be called by addresses with BURNER_ROLE (BridgeB)
     */
    function burnFrom(
        address from,
        uint256 amount
    ) public override onlyRole(BURNER_ROLE) whenNotPaused {
        require(from != address(0), "Cannot burn from zero address");
        require(amount > 0, "Cannot burn zero amount");

        _burn(from, amount);
        emit TokensBurned(from, amount, msg.sender);
    }

    // ============ Admin Functions ============

    /**
     * @notice Pause token transfers
     * @dev Only callable by PAUSER_ROLE
     */
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause token transfers
     * @dev Only callable by PAUSER_ROLE
     */
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    // ============ View Functions ============

    /**
     * @notice Get token decimals
     * @return Number of decimals
     */
    function decimals() public view virtual override returns (uint8) {
        return _decimals;
    }

    // ============ Internal Functions ============

    /**
     * @notice Hook that is called before any transfer of tokens
     * @dev Prevents transfers when paused
     */
    function _update(
        address from,
        address to,
        uint256 value
    ) internal virtual override whenNotPaused {
        super._update(from, to, value);
    }
}
