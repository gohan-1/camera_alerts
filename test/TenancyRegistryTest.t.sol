// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";
import {DeployTenancyRegister} from "../script/DeployTenancyRegister.s.sol";
import {HelperConfig} from "../script/HelperConfig.s.sol";

contract TenancyRegisterTest is Test {
    address admin;
    address ops;
    address registrarOnly = makeAddr("registrarOnly");
    address revokerOnly = makeAddr("revokerOnly");
    address stranger = makeAddr("stranger");
    TenancyRegistry tenancyRegistry;
    HelperConfig helperConfig;
    bytes32 internal constant DATA_HASH =
        keccak256("v1|tenancy|plates|expiry|salt");
    bytes32 internal constant DATA_HASH_2 =
        keccak256("v1|tenancy|newplates|expiry|salt");
    function setUp() external {
        // for integration testing, we can deploy the contract using the script
        DeployTenancyRegister deployer = new DeployTenancyRegister();
     
    (tenancyRegistry, helperConfig) = deployer.run();
    (admin, ops) = helperConfig.activeNetworkConfig();
    assertTrue(
        tenancyRegistry.hasRole(tenancyRegistry.REGISTRAR_ROLE(), ops),
        "ops from HelperConfig lacks REGISTRAR_ROLE"
    );
        //    tenancyRegistry = new TenancyRegistry(admin, ops);
    }

//     function _register(bytes32 id, uint64 expiry) internal {
//            vm.prank(ops);
//         tenancyRegistry.register(id, DATA_HASH, expiry);
//     }

//     function testRegister() public {
//         bytes32 id = keccak256("tenant1");

//         _register(id, 1000);

//         (bytes32 hash, uint64 expiry, bool active) = tenancyRegistry.getRecord(
//             id
//         );
//         assertEq(hash, DATA_HASH);
//         assertEq(active, true);
//         assertEq(expiry, 1000);
//     }


    
}
