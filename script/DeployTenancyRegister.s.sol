// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

import {HelperConfig} from "./HelperConfig.s.sol";

contract DeployTenancyRegister is Script {
    function run() external  returns(TenancyRegistry, HelperConfig){

        HelperConfig helperConfig = new HelperConfig();

        (address ethUsdmulti,address opsAdress)= helperConfig.activeNetworkConfig();

        console.log(ethUsdmulti);
        vm.startBroadcast();
        TenancyRegistry tenancyRegistry =   new TenancyRegistry(ethUsdmulti,opsAdress);

        vm.stopBroadcast(); 

        return (tenancyRegistry,helperConfig);

    }

}