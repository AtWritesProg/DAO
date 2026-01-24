// test/WrappedToken.t.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/WrappedToken.sol";

contract WrappedTokenTest is Test {
    WrappedToken public wrappedToken;

    address public admin;
    address public minter;
    address public burner;
    address public user;
    address public attacker;

    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant BURNER_ROLE = keccak256("BURNER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    uint256 public constant MINT_AMOUNT = 100 ether;

    event TokensMinted(
        address indexed to,
        uint256 amount,
        address indexed minter
    );
    event TokensBurned(
        address indexed from,
        uint256 amount,
        address indexed burner
    );

    function setUp() public {
        admin = address(this);
        minter = makeAddr("minter");
        burner = makeAddr("burner");
        user = makeAddr("user");
        attacker = makeAddr("attacker");

        wrappedToken = new WrappedToken(
            "Wrapped Test Token",
            "WTEST",
            18,
            admin
        );

        // Grant roles
        wrappedToken.grantRole(MINTER_ROLE, minter);
        wrappedToken.grantRole(BURNER_ROLE, burner);

        vm.label(address(wrappedToken), "WrappedToken");
        vm.label(minter, "Minter");
        vm.label(burner, "Burner");
        vm.label(user, "User");
    }

    // ============ Constructor Tests ============

    function test_Constructor_Success() public {
        assertEq(wrappedToken.name(), "Wrapped Test Token");
        assertEq(wrappedToken.symbol(), "WTEST");
        assertEq(wrappedToken.decimals(), 18);
        assertTrue(
            wrappedToken.hasRole(wrappedToken.DEFAULT_ADMIN_ROLE(), admin)
        );
    }

    function test_Constructor_RevertsOnZeroAdmin() public {
        vm.expectRevert("Invalid admin address");
        new WrappedToken("Test", "TST", 18, address(0));
    }

    // ============ Mint Function Tests ============

    function test_Mint_Success() public {
        vm.prank(minter);

        vm.expectEmit(true, true, false, true);
        emit TokensMinted(user, MINT_AMOUNT, minter);

        wrappedToken.mint(user, MINT_AMOUNT);

        assertEq(wrappedToken.balanceOf(user), MINT_AMOUNT);
        assertEq(wrappedToken.totalSupply(), MINT_AMOUNT);
    }

    function test_Mint_RevertsWhenNotMinter() public {
        vm.prank(attacker);
        vm.expectRevert();
        wrappedToken.mint(user, MINT_AMOUNT);
    }

    function test_Mint_RevertsOnZeroAddress() public {
        vm.prank(minter);
        vm.expectRevert("Cannot mint to zero address");
        wrappedToken.mint(address(0), MINT_AMOUNT);
    }

    function test_Mint_RevertsOnZeroAmount() public {
        vm.prank(minter);
        vm.expectRevert("Cannot mint zero amount");
        wrappedToken.mint(user, 0);
    }

    function test_Mint_RevertsWhenPaused() public {
        wrappedToken.pause();

        vm.prank(minter);
        vm.expectRevert();
        wrappedToken.mint(user, MINT_AMOUNT);
    }

    function testFuzz_Mint_VariousAmounts(uint256 amount) public {
        vm.assume(amount > 0 && amount < type(uint128).max);

        vm.prank(minter);
        wrappedToken.mint(user, amount);

        assertEq(wrappedToken.balanceOf(user), amount);
    }

    // ============ Burn Function Tests ============

    function test_BurnFrom_Success() public {
        // First mint some tokens
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        vm.prank(burner);

        vm.expectEmit(true, true, false, true);
        emit TokensBurned(user, MINT_AMOUNT, burner);

        wrappedToken.burnFrom(user, MINT_AMOUNT);

        assertEq(wrappedToken.balanceOf(user), 0);
        assertEq(wrappedToken.totalSupply(), 0);
    }

    function test_BurnFrom_RevertsWhenNotBurner() public {
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        vm.prank(attacker);
        vm.expectRevert();
        wrappedToken.burnFrom(user, MINT_AMOUNT);
    }

    function test_BurnFrom_RevertsOnZeroAddress() public {
        vm.prank(burner);
        vm.expectRevert("Cannot burn from zero address");
        wrappedToken.burnFrom(address(0), MINT_AMOUNT);
    }

    function test_BurnFrom_RevertsOnZeroAmount() public {
        vm.prank(burner);
        vm.expectRevert("Cannot burn zero amount");
        wrappedToken.burnFrom(user, 0);
    }

    function test_BurnFrom_RevertsWhenPaused() public {
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        wrappedToken.pause();

        vm.prank(burner);
        vm.expectRevert();
        wrappedToken.burnFrom(user, MINT_AMOUNT);
    }

    function test_BurnFrom_RevertsOnInsufficientBalance() public {
        vm.prank(minter);
        wrappedToken.mint(user, 50 ether);

        vm.prank(burner);
        vm.expectRevert();
        wrappedToken.burnFrom(user, MINT_AMOUNT);
    }

    // ============ Pause/Unpause Tests ============

    function test_Pause_Success() public {
        wrappedToken.pause();
        assertTrue(wrappedToken.paused());
    }

    function test_Pause_RevertsWhenNotPauser() public {
        vm.prank(attacker);
        vm.expectRevert();
        wrappedToken.pause();
    }

    function test_Unpause_Success() public {
        wrappedToken.pause();
        wrappedToken.unpause();
        assertFalse(wrappedToken.paused());
    }

    function test_Transfer_RevertsWhenPaused() public {
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        wrappedToken.pause();

        vm.prank(user);
        vm.expectRevert();
        wrappedToken.transfer(attacker, 10 ether);
    }

    // ============ Access Control Tests ============

    function test_GrantRole_Success() public {
        address newMinter = makeAddr("newMinter");

        wrappedToken.grantRole(MINTER_ROLE, newMinter);
        assertTrue(wrappedToken.hasRole(MINTER_ROLE, newMinter));

        vm.prank(newMinter);
        wrappedToken.mint(user, MINT_AMOUNT);
    }

    function test_RevokeRole_Success() public {
        wrappedToken.revokeRole(MINTER_ROLE, minter);
        assertFalse(wrappedToken.hasRole(MINTER_ROLE, minter));

        vm.prank(minter);
        vm.expectRevert();
        wrappedToken.mint(user, MINT_AMOUNT);
    }

    function test_RenounceRole_Success() public {
        vm.prank(minter);
        wrappedToken.renounceRole(MINTER_ROLE, minter);

        assertFalse(wrappedToken.hasRole(MINTER_ROLE, minter));
    }

    // ============ ERC20 Standard Tests ============

    function test_Transfer_Success() public {
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        vm.prank(user);
        wrappedToken.transfer(attacker, 50 ether);

        assertEq(wrappedToken.balanceOf(user), 50 ether);
        assertEq(wrappedToken.balanceOf(attacker), 50 ether);
    }

    function test_Approve_Success() public {
        vm.prank(user);
        wrappedToken.approve(attacker, MINT_AMOUNT);

        assertEq(wrappedToken.allowance(user, attacker), MINT_AMOUNT);
    }

    function test_TransferFrom_Success() public {
        vm.prank(minter);
        wrappedToken.mint(user, MINT_AMOUNT);

        vm.prank(user);
        wrappedToken.approve(attacker, 50 ether);

        vm.prank(attacker);
        wrappedToken.transferFrom(user, attacker, 50 ether);

        assertEq(wrappedToken.balanceOf(attacker), 50 ether);
    }
}
