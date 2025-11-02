// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Multi_Signature_Wallet} from "../src/Multi_Signature_Wallet.sol";

contract DeployMultiSignatureWallet is Script {
    function run() external returns (Multi_Signature_Wallet, HelperConfig) {
        HelperConfig helper = new HelperConfig();

        address[] memory owners = helper.getOnwer();
        uint256 requestConfirmation = helper.getRequireConfirmation();

        vm.startBroadcast();
        Multi_Signature_Wallet multi_Signature_Wallet = new Multi_Signature_Wallet(owners, requestConfirmation);
        vm.stopBroadcast();

        return (multi_Signature_Wallet, helper);
    }
}
