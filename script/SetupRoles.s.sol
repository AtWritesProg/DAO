// script/05_SetupRoles.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../src/WrappedToken.sol";
import "./helper/DeloymentHelper.s.sol";

/**
 * @title Setup Roles
 * @notice Grants MINTER_ROLE and BURNER_ROLE to BridgeB
 * @dev Run: forge script script/05_SetupRoles.s.sol:SetupRoles --rpc-url amoy --broadcast -vvvv
 */
contract SetupRoles is DeploymentHelper {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address wrappedTokenAddress = vm.envAddress("WRAPPED_TOKEN_ADDRESS");
        address bridgeBAddress = vm.envAddress("BRIDGE_B_ADDRESS");

        console.log("Setting up roles...");
        console.log("Wrapped Token:", wrappedTokenAddress);
        console.log("BridgeB:", bridgeBAddress);

        logSeparator();

        vm.startBroadcast(deployerPrivateKey);

        WrappedToken wrappedToken = WrappedToken(wrappedTokenAddress);

        // Grant MINTER_ROLE to BridgeB
        bytes32 MINTER_ROLE = keccak256("MINTER_ROLE");
        wrappedToken.grantRole(MINTER_ROLE, bridgeBAddress);
        console.log("Granted MINTER_ROLE to BridgeB");

        // Grant BURNER_ROLE to BridgeB
        bytes32 BURNER_ROLE = keccak256("BURNER_ROLE");
        wrappedToken.grantRole(BURNER_ROLE, bridgeBAddress);
        console.log("Granted BURNER_ROLE to BridgeB");

        vm.stopBroadcast();

        logSeparator();

        // Verify roles
        bool hasMinterRole = wrappedToken.hasRole(MINTER_ROLE, bridgeBAddress);
        bool hasBurnerRole = wrappedToken.hasRole(BURNER_ROLE, bridgeBAddress);

        console.log("Verification:");
        console.log("BridgeB has MINTER_ROLE:", hasMinterRole);
        console.log("BridgeB has BURNER_ROLE:", hasBurnerRole);

        if (hasMinterRole && hasBurnerRole) {
            console.log("SUCCESS: All roles granted correctly!");
        } else {
            console.log("ERROR: Role grant verification failed!");
        }

        logSeparator();
        console.log("DEPLOYMENT COMPLETE!");
        console.log("You can now start using the bridge.");
    }
}
