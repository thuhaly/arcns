// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {ArcNS} from "../src/ArcNS.sol";
import {MockUSDC} from "../src/MockUSDC.sol";

/// @notice Deploy ArcNS to Arc Testnet or local anvil.
/// Usage:
///   forge script script/Deploy.s.sol --rpc-url <RPC> --broadcast
contract DeployScript is Script {
    // Config — override with env vars
    address USDC_ADDRESS = vm.envOr("USDC_ADDRESS", address(0));
    uint256 REG_FEE = vm.envOr("REG_FEE", uint256(5 * 1e6));    // 5 USDC
    uint256 YEARLY_FEE = vm.envOr("YEARLY_FEE", uint256(2 * 1e6)); // 2 USDC/year

    function run() external {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);

        console.log("Deployer:", deployer);
        console.log("USDC address:", USDC_ADDRESS);

        vm.startBroadcast(deployerKey);

        // Deploy MockUSDC if no real USDC address provided (for local testing)
        if (USDC_ADDRESS == address(0)) {
            MockUSDC mock = new MockUSDC();
            USDC_ADDRESS = address(mock);
            console.log("MockUSDC deployed at:", USDC_ADDRESS);
        }

        ArcNS arcns = new ArcNS(USDC_ADDRESS, REG_FEE, YEARLY_FEE);
        console.log("ArcNS deployed at:", address(arcns));
        console.log("Registration fee:", REG_FEE, "(USDC)");
        console.log("Yearly renewal fee:", YEARLY_FEE, "(USDC)");

        vm.stopBroadcast();
    }
}
