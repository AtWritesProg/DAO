// script/04_DeployBridgeB.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../src/BridgeB.sol";
import "./helper/DeloymentHelper.s.sol";

/**
 * @title Deploy BridgeB
 * @notice Deploys BridgeB contract on Polygon Amoy
 * @dev Run: forge script script/04_DeployBridgeB.s.sol:DeployBridgeB --rpc-url amoy --broadcast --verify -vvvv
 */
contract DeployBridgeB is DeploymentHelper {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address relayer = getRelayerAddress();
        address wrappedToken = vm.envAddress("WRAPPED_TOKEN_ADDRESS");
        uint256 minBridgeAmount = vm.envUint("MIN_BRIDGE_AMOUNT");
        uint256 maxBridgeAmount = vm.envUint("MAX_BRIDGE_AMOUNT");

        console.log("Deploying BridgeB...");
        console.log("Deployer:");
        console.logAddress(deployer);
        console.log("Relayer:");
        console.logAddress(relayer);
        console.log("Wrapped Token:");
        console.logAddress(wrappedToken);
        console.log("Source Chain ID: 11155111 (Ethereum Sepolia)");
        console.log("Min Bridge Amount:");
        console.log(minBridgeAmount);
        console.log("Max Bridge Amount:");
        console.log(maxBridgeAmount);

        logSeparator();

        vm.startBroadcast(deployerPrivateKey);

        BridgeB bridgeB = new BridgeB(
            wrappedToken,
            relayer,
            11155111, // Ethereum Sepolia chain ID
            minBridgeAmount,
            maxBridgeAmount
        );

        vm.stopBroadcast();

        logDeployment("BridgeB", address(bridgeB));
        console.log("Wrapped Token:");
        console.logAddress(address(bridgeB.wrappedToken()));
        console.log("Relayer:");
        console.logAddress(bridgeB.relayer());
        console.log("Source Chain ID:");
        console.log(bridgeB.sourceChainId());
        console.log("Min Bridge Amount:");
        console.log(bridgeB.minBridgeAmount());
        console.log("Max Bridge Amount:");
        console.log(bridgeB.maxBridgeAmount());
        console.log("Owner:");
        console.logAddress(bridgeB.owner());

        logSeparator();
        console.log("SAVE THIS ADDRESS TO .env as BRIDGE_B_ADDRESS:");
        console.log(address(bridgeB));
        logSeparator();

        console.log("NEXT STEPS:");
        console.log("1. Save the address above to .env");
        console.log("2. Run the SetupRoles script to grant permissions");
    }
}
