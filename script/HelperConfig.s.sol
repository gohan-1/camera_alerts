// SPDX-License-Identifier: MIT

//1. Deploy mocks when we are on local anvil chain
//2. keep track of contract adress accross different chains
//3. Sepolia ETH/USD
//4. Mainnet ETH/USD
// Deployt

pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";

contract HelperConfig is Script {
    NetWorkConfig public activeNetworkConfig;
    struct NetWorkConfig {
        address multisigAdmin;
        address operationalKey;
    }

    // anvil's deterministic accounts #0 and #1
    address public constant ANVIL_ADMIN =
        0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address public constant ANVIL_OPS =
        0x70997970C51812dc3A010C7d01b50e0d17dc79C8;

    constructor() {
        if (block.chainid == 11155111) {
            activeNetworkConfig = getSepoliaConfig();
        } else {
            activeNetworkConfig = getAnvilEthConfig();
        }
    }

    function getSepoliaConfig() public pure returns (NetWorkConfig memory) {
        NetWorkConfig memory sepoliaConfig = NetWorkConfig({
            multisigAdmin: 0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F,
            operationalKey: 0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F
        });
        return sepoliaConfig;
    }

    function getAnvilEthConfig() public pure returns (NetWorkConfig memory) {
        return
            NetWorkConfig({
                multisigAdmin: ANVIL_ADMIN,
                operationalKey: ANVIL_OPS
            });
    }

    function getMainnetConfig() public pure returns (NetWorkConfig memory) {
        NetWorkConfig memory sepoliaConfig = NetWorkConfig({
            multisigAdmin: 0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F,
            operationalKey: 0xE7326194aC534B2BfF4dFa47b100734d8fBE7F8F
        });
        return sepoliaConfig;
    }
}
