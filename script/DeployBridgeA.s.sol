// script/02_DeployBridgeA.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {console} from "forge-std/console.sol";
import "../src/BridgeA.sol";
import "./helper/DeloymentHelper.s.sol";

/**
 * @title Deploy BridgeA
 * @notice Deploys BridgeA contract on Sepolia
 * @dev Run: forge script script/02_DeployBridgeA.s.sol:DeployBridgeA --rpc-url sepolia --broadcast --verify -vvvv
 */
contract DeployBridgeA is DeploymentHelper {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address relayer = getRelayerAddress();
        address testToken = vm.envAddress("TEST_TOKEN_ADDRESS");
        uint256 confirmationBlocks = vm.envUint("CONFIRMATION_BLOCKS");

        console.log("Deploying BridgeA...");
        console.log("Deployer:", deployer);
        console.log("Relayer:", relayer);
        console.log("Test Token:", testToken);
        console.log("Destination Chain ID: 80002 (Polygon Amoy)");
        console.log("Confirmation Blocks:", confirmationBlocks);

        logSeparator();

        vm.startBroadcast(deployerPrivateKey);

        BridgeA bridgeA = new BridgeA(
            testToken,
            relayer,
            80002, // Polygon Amoy chain ID
            confirmationBlocks
        );

        vm.stopBroadcast();

        logDeployment("BridgeA", address(bridgeA));
        console.log("Token:");
        console.logAddress(address(bridgeA.token()));
        console.log("Relayer:");
        console.logAddress(bridgeA.relayer());
        console.log("Destination Chain ID:");
        console.log(bridgeA.destinationChainId());
        console.log("Confirmation Blocks:");
        console.log(bridgeA.confirmationBlocks());
        console.log("Owner:");
        console.logAddress(bridgeA.owner());

        logSeparator();
        console.log("SAVE THIS ADDRESS TO .env as BRIDGE_A_ADDRESS:");
        console.log(address(bridgeA));
        logSeparator();

        console.log("NEXT STEPS:");
        console.log("1. Save the address above to .env");
        console.log("2. Approve BridgeA to spend your test tokens");
        console.log("3. Test the lock function");
    }
}
