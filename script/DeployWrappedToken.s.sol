// script/03_DeployWrappedToken.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../src/WrappedToken.sol";
import "./helper/DeloymentHelper.s.sol";

/**
 * @title Deploy WrappedToken
 * @notice Deploys WrappedToken contract on Polygon Amoy
 * @dev Run: forge script script/03_DeployWrappedToken.s.sol:DeployWrappedToken --rpc-url amoy --broadcast --verify -vvvv
 */
contract DeployWrappedToken is DeploymentHelper {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("Deploying WrappedToken...");
        console.log("Deployer:");
        console.logAddress(deployer);
        console.log("Admin:");
        console.logAddress(deployer);

        logSeparator();

        vm.startBroadcast(deployerPrivateKey);

        WrappedToken wrappedToken = new WrappedToken(
            "Wrapped Test Bridge Token",
            "WTBT",
            18,
            deployer
        );

        vm.stopBroadcast();

        logDeployment("WrappedToken", address(wrappedToken));
        console.log("Token Name:");
        console.log(wrappedToken.name());
        console.log("Token Symbol:");
        console.log(wrappedToken.symbol());
        console.log("Token Decimals:");
        console.log(wrappedToken.decimals());
        console.log("Total Supply:");
        console.log(wrappedToken.totalSupply());
        console.log("Admin:");
        console.logAddress(deployer);

        logSeparator();
        console.log("SAVE THIS ADDRESS TO .env as WRAPPED_TOKEN_ADDRESS:");
        console.log(address(wrappedToken));
        logSeparator();

        console.log("NEXT STEPS:");
        console.log("1. Save the address above to .env");
        console.log("2. Deploy BridgeB");
        console.log("3. Grant MINTER_ROLE and BURNER_ROLE to BridgeB");
    }
}
