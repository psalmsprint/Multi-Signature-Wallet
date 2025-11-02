// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script, console} from "forge-std/Script.sol";

contract HelperConfig is Script {
    struct NetworkConfig {
        address[] owners;
        uint256 requestConfirmation;
    }

    NetworkConfig public activeNetworkConfig;

    constructor() {
        if (block.chainid == 11155111) {
            activeNetworkConfig = getSepoliaConfig();
        } else if (block.chainid == 1) {
            activeNetworkConfig = getMainnetETHConfig();
        } else {
            activeNetworkConfig = getOrCreateAnvilConfig();
        }
    }

    function getSepoliaConfig() public pure returns (NetworkConfig memory) {
        address[] memory owners = new address[](3);
        owners[0] = 0xC7a2e256FF1b3a09eab71f0fD54c0326982De4e9;

        NetworkConfig memory sepolia = NetworkConfig({owners: owners, requestConfirmation: 3});

        return sepolia;
    }

    function getMainnetETHConfig() public pure returns (NetworkConfig memory) {
        address[] memory owners = new address[](1);
        owners[0] = 0xC7a2e256FF1b3a09eab71f0fD54c0326982De4e9;

        NetworkConfig memory mainnet = NetworkConfig({owners: owners, requestConfirmation: 3});

        return mainnet;
    }

    function getOrCreateAnvilConfig() public view returns (NetworkConfig memory) {
        if (activeNetworkConfig.owners.length > 0) {
            return activeNetworkConfig;
        }

        address[] memory owners = new address[](3);
        owners[0] = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
        owners[1] = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
        owners[2] = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;

        NetworkConfig memory anvil = NetworkConfig({owners: owners, requestConfirmation: 3});

        return anvil;
    }

    function getOnwer() public view returns (address[] memory) {
        return activeNetworkConfig.owners;
    }

    function getRequireConfirmation() public view returns (uint256) {
        return activeNetworkConfig.requestConfirmation;
    }
}
