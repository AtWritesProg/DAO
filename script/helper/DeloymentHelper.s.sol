// script/helpers/DeploymentHelper.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";

contract DeploymentHelper is Script {
    function getDeployerAddress() internal view returns (address) {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        return vm.addr(deployerPrivateKey);
    }

    function getRelayerAddress() internal view returns (address) {
        uint256 relayerPrivateKey = vm.envUint("RELAYER_PRIVATE_KEY");
        return vm.addr(relayerPrivateKey);
    }

    function logDeployment(
        string memory contractName,
        address contractAddress
    ) internal view {
        console.log("=====================================");
        console.log(string.concat(contractName, " deployed at:"));
        console.log(contractAddress);
        console.log("=====================================");
    }

    function logSeparator() internal view {
        console.log("\n=====================================\n");
    }

    function saveDeploymentInfo(
        string memory filename,
        string memory key,
        address value
    ) internal {
        string memory json = vm.serializeAddress("deployment", key, value);
        vm.writeJson(json, string.concat("./deployments/", filename, ".json"));
    }
}
