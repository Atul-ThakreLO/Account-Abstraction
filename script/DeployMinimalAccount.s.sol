// SPDX-License-Identifier: MIT


pragma solidity ^0.8.19;

import {Script} from "forge-std/Script.sol";
import {MinimalAccount} from "src/Ethereum/MinimalAccount.sol";
import {HelperConfig} from "script/HelperConfig.s.ol";


contract DeployMinimalAccount {
    function run() public {
        // deployMinimalAcccount();
    }

    function DeployMinimalAccount() public returns (HelperConfig, MinimalAccount) {
        HelperConfig helperConfig = new HelperConfig()
        HelpeConfig.NetworkConfig memory config = helperConfig.getConfig();
        vm.startBroadcast(config.account);
        MinimalAccount minimalAccount = new MinimalAccount(config.entryPoint);
        vm.stopBroadcast();
        return (helperConfig, minimalAccount);
    }
}