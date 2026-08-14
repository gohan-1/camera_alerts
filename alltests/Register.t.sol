// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./utils/BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title register() — TL-01, write-once (INV-4)
contract RegisterTest is BaseTest {
    event RecordRegistered(bytes32 indexed recordId, bytes32 dataHash, uint64 expiry);

    // --- happy path -----------------------------------------------------

    function test_Register_StoresRecordAsActive() public {
        _register();

        assertEq(_dataHash(REC), DATA_HASH, "dataHash");
        assertEq(_expiry(REC), EXPIRY, "expiry");
        assertEq(
            uint8(_status(REC)),
            uint8(TenancyRegistry.Status.Active),
            "status must be Active"
        );
    }

    function test_Register_EmitsRecordRegistered() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordRegistered(REC, DATA_HASH, EXPIRY);

        vm.prank(ops);
        reg.register(REC, DATA_HASH, EXPIRY);
    }

    function test_Register_MultipleDistinctRecords() public {
        _register(REC, EXPIRY);
        _register(REC2, EXPIRY + 1 days);

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
        assertEq(uint8(_status(REC2)), uint8(TenancyRegistry.Status.Active));
        assertEq(_expiry(REC2), EXPIRY + 1 days);
    }

    /// @dev Documented behaviour: the contract deliberately does NOT validate
    ///      expiry against block.timestamp. The record anchors but is invalid.
    function test_Register_ExpiryInPast_IsAllowedButInvalid() public {
        _register(REC, T0 - 1);

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
        assertFalse(reg.isRecordValid(REC), "past expiry => not valid");
    }

    function test_Register_ExpiryZero_IsAllowedButInvalid() public {
        _register(REC, 0);
        assertFalse(reg.isRecordValid(REC));
    }

    // --- reverts --------------------------------------------------------

    function test_RevertWhen_RecordIdIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.register(bytes32(0), DATA_HASH, EXPIRY);
    }

    function test_RevertWhen_DataHashIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.register(REC, bytes32(0), EXPIRY);
    }

    function test_RevertWhen_RecordAlreadyExists() public {
        _register();

        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(TenancyRegistry.RecordAlreadyExists.selector, REC)
        );
        reg.register(REC, DATA_HASH_2, EXPIRY + 1);
    }

    function test_RevertWhen_ReRegisteringSuspendedRecord() public {
        _register();
        vm.prank(ops);
        reg.suspend(REC);

        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(TenancyRegistry.RecordAlreadyExists.selector, REC)
        );
        reg.register(REC, DATA_HASH, EXPIRY);
    }

    /// @dev INV-4 + INV-3: a revoked id is burned forever; returning tenants
    ///      must get a fresh id off-chain.
    function test_RevertWhen_ReRegisteringRevokedRecord() public {
        _register();
        vm.prank(ops);
        reg.revoke(REC);

        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(TenancyRegistry.RecordAlreadyExists.selector, REC)
        );
        reg.register(REC, DATA_HASH, EXPIRY);
    }

    function test_RevertWhen_CallerLacksRegistrarRole() public {
        _expectUnauthorized(stranger, REGISTRAR);
        vm.prank(stranger);
        reg.register(REC, DATA_HASH, EXPIRY);
    }

    /// @dev Role separation: the REVOKER key must not be able to mint records.
    function test_RevertWhen_RevokerTriesToRegister() public {
        _expectUnauthorized(revokerOnly, REGISTRAR);
        vm.prank(revokerOnly);
        reg.register(REC, DATA_HASH, EXPIRY);
    }

    /// @dev The governance multisig holds role management only — no operations.
    function test_RevertWhen_AdminTriesToRegister() public {
        _expectUnauthorized(admin, REGISTRAR);
        vm.prank(admin);
        reg.register(REC, DATA_HASH, EXPIRY);
    }
}
