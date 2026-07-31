// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "forge-std/Script.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

contract DeployTenancyRegister is Script {
    function run() external returns(TenancyRegistry){
        vm.startBroadcast();
        TenancyRegistry tenancyRegistry = new TenancyRegistry(0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F,0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F);

        vm.stopBroadcast(); 

        return tenancyRegistry;

    }

}