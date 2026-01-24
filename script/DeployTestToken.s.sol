// script/01_DeployTestToken.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "../test/mocks/MockERC20.sol";
import "./helper/DeloymentHelper.s.sol";

/**
 * @title Deploy Test Token
 * @notice Deploys a test ERC-20 token on Sepolia for bridge testing
 * @dev Run: forge script script/01_DeployTestToken.s.sol:DeployTestToken --rpc-url sepolia --broadcast --verify -vvvv
 */
contract DeployTestToken is DeploymentHelper {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("Deploying Test Token...");
        console.log("Deployer:");
        console.logAddress(deployer);
        console.log("Deployer balance:");
        console.log(deployer.balance);

        logSeparator();

        vm.startBroadcast(deployerPrivateKey);

        // Deploy test token with 18 decimals
        MockERC20 testToken = new MockERC20("Test Bridge Token", "TBT", 18);

        // Mint initial supply to deployer (10,000 tokens)
        testToken.mint(deployer, 10_000 ether);

        vm.stopBroadcast();

        logDeployment("Test Token", address(testToken));
        console.log("Token Name:");
        console.log(testToken.name());
        console.log("Token Symbol:");
        console.log(testToken.symbol());
        console.log("Token Decimals:");
        console.log(testToken.decimals());
        console.log("Initial Supply (tokens):");
        console.log(testToken.totalSupply() / 1e18);
        console.log("Deployer Balance (tokens):");
        console.log(testToken.balanceOf(deployer) / 1e18);

        logSeparator();
        console.log("SAVE THIS ADDRESS TO .env as TEST_TOKEN_ADDRESS:");
        console.log(address(testToken));
        logSeparator();
    }
}
