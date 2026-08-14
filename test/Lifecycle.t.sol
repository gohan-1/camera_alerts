// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title suspend / reactivate / revoke / extend / updateHash — TL-02, TL-03, TL-05
contract LifecycleTest is BaseTest {
    event RecordStatusChanged(
        bytes32 indexed recordId,
        TenancyRegistry.Status newStatus
    );
    event RecordExtended(bytes32 indexed recordId, uint64 newExpiry);
    event RecordHashUpdated(bytes32 indexed recordId, bytes32 newDataHash);

    function setUp() public override {
        super.setUp();
        _register();
    }

    // =====================================================================
    // suspend  (Active -> Suspended)
    // =====================================================================

    function test_Suspend_FromActive() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordStatusChanged(REC, TenancyRegistry.Status.Suspended);

        vm.prank(revokerOnly);
        reg.suspend(REC);

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Suspended));
        assertFalse(reg.isRecordValid(REC), "suspended => invalid");
    }

    function test_Suspend_DoesNotTouchExpiryOrHash() public {
        vm.prank(ops);
        reg.suspend(REC);

        assertEq(_expiry(REC), EXPIRY);
        assertEq(_dataHash(REC), DATA_HASH);
    }

    function test_RevertWhen_SuspendingNonExistentRecord() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC2
            )
        );
        reg.suspend(REC2);
    }

    function test_RevertWhen_SuspendingAlreadySuspended() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.suspend(REC);
        vm.stopPrank();
    }

    function test_RevertWhen_SuspendingRevoked() public {
        vm.startPrank(ops);
        reg.revoke(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.suspend(REC);
        vm.stopPrank();
    }

    function test_RevertWhen_RegistrarTriesToSuspend() public {
        _expectUnauthorized(registrarOnly, REVOKER);
        vm.prank(registrarOnly);
        reg.suspend(REC);
    }

    // =====================================================================
    // reactivate  (Suspended -> Active)
    // =====================================================================

    function test_Reactivate_FromSuspended() public {
        vm.prank(ops);
        reg.suspend(REC);

        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordStatusChanged(REC, TenancyRegistry.Status.Active);

        vm.prank(revokerOnly);
        reg.reactivate(REC);

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
        assertTrue(reg.isRecordValid(REC));
    }

    function test_Reactivate_RoundTripIsIdempotentOnData() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        reg.reactivate(REC);
        vm.stopPrank();

        assertEq(_dataHash(REC), DATA_HASH);
        assertEq(_expiry(REC), EXPIRY);
    }

    function test_RevertWhen_ReactivatingActive() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotSuspended.selector,
                REC
            )
        );
        reg.reactivate(REC);
    }

    /// @dev INV-3: Revoked is terminal, reactivate must not be an escape hatch.
    function test_RevertWhen_ReactivatingRevoked() public {
        vm.startPrank(ops);
        reg.revoke(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotSuspended.selector,
                REC
            )
        );
        reg.reactivate(REC);
        vm.stopPrank();
    }

    function test_RevertWhen_ReactivatingNonExistent() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotSuspended.selector,
                REC2
            )
        );
        reg.reactivate(REC2);
    }

    function test_RevertWhen_RegistrarTriesToReactivate() public {
        vm.prank(ops);
        reg.suspend(REC);

        _expectUnauthorized(registrarOnly, REVOKER);
        vm.prank(registrarOnly);
        reg.reactivate(REC);
    }

    // =====================================================================
    // revoke  ({Active, Suspended} -> Revoked, terminal)
    // =====================================================================

    function test_Revoke_FromActive() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordStatusChanged(REC, TenancyRegistry.Status.Revoked);

        vm.prank(revokerOnly);
        reg.revoke(REC);

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Revoked));
        assertFalse(reg.isRecordValid(REC));
    }

    function test_Revoke_FromSuspended() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        reg.revoke(REC);
        vm.stopPrank();

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Revoked));
    }

    /// @dev INV-3: no function transitions a record out of Revoked.
    function test_Revoke_IsTerminal_NoFunctionEscapes() public {
        vm.startPrank(ops);
        reg.revoke(REC);

        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotSuspended.selector,
                REC
            )
        );
        reg.reactivate(REC);

        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.suspend(REC);

        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.extend(REC, EXPIRY + 1 days);

        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.updateHash(REC, DATA_HASH_2);

        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordAlreadyExists.selector,
                REC
            )
        );
        reg.register(REC, DATA_HASH, EXPIRY);
        vm.stopPrank();

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Revoked));
    }

    function test_RevertWhen_RevokingAlreadyRevoked() public {
        vm.startPrank(ops);
        reg.revoke(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotRevocable.selector,
                REC
            )
        );
        reg.revoke(REC);
        vm.stopPrank();
    }

    function test_RevertWhen_RevokingNonExistent() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotRevocable.selector,
                REC2
            )
        );
        reg.revoke(REC2);
    }

    function test_RevertWhen_RegistrarTriesToRevoke() public {
        _expectUnauthorized(registrarOnly, REVOKER);
        vm.prank(registrarOnly);
        reg.revoke(REC);
    }

    // =====================================================================
    // extend  (TL-02, strictly increasing)
    // =====================================================================

    function test_Extend_IncreasesExpiry() public {
        uint64 newExpiry = EXPIRY + 30 days;

        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordExtended(REC, newExpiry);

        vm.prank(registrarOnly);
        reg.extend(REC, newExpiry);

        assertEq(_expiry(REC), newExpiry);
    }

    function test_Extend_MinimalIncrementOfOneSecond() public {
        vm.prank(ops);
        reg.extend(REC, EXPIRY + 1);
        assertEq(_expiry(REC), EXPIRY + 1);
    }

    function test_Extend_Repeatedly() public {
        vm.startPrank(ops);
        reg.extend(REC, EXPIRY + 1 days);
        reg.extend(REC, EXPIRY + 2 days);
        reg.extend(REC, EXPIRY + 3 days);
        vm.stopPrank();

        assertEq(_expiry(REC), EXPIRY + 3 days);
    }

    function test_Extend_DoesNotTouchHashOrStatus() public {
        vm.prank(ops);
        reg.extend(REC, EXPIRY + 1 days);

        assertEq(_dataHash(REC), DATA_HASH);
        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
    }

    function test_RevertWhen_ExtendingToSameExpiry() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.ExpiryNotExtended.selector,
                REC,
                EXPIRY,
                EXPIRY
            )
        );
        reg.extend(REC, EXPIRY);
    }

    /// @dev No shrink function exists by design (FSD EC-02).
    function test_RevertWhen_ExtendingToEarlierExpiry() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.ExpiryNotExtended.selector,
                REC,
                EXPIRY,
                EXPIRY - 1
            )
        );
        reg.extend(REC, EXPIRY - 1);
    }

    function test_RevertWhen_ExtendingToZero() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.ExpiryNotExtended.selector,
                REC,
                EXPIRY,
                uint64(0)
            )
        );
        reg.extend(REC, 0);
    }

    function test_RevertWhen_ExtendingSuspendedRecord() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.extend(REC, EXPIRY + 1 days);
        vm.stopPrank();
    }

    function test_RevertWhen_ExtendingNonExistent() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC2
            )
        );
        reg.extend(REC2, EXPIRY + 1 days);
    }

    function test_RevertWhen_RevokerTriesToExtend() public {
        _expectUnauthorized(revokerOnly, REGISTRAR);
        vm.prank(revokerOnly);
        reg.extend(REC, EXPIRY + 1 days);
    }

    // =====================================================================
    // updateHash  (TL-05)
    // =====================================================================

    function test_UpdateHash_ReplacesHashOnly() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit RecordHashUpdated(REC, DATA_HASH_2);

        vm.prank(registrarOnly);
        reg.updateHash(REC, DATA_HASH_2);

        assertEq(_dataHash(REC), DATA_HASH_2);
        assertEq(_expiry(REC), EXPIRY, "expiry untouched");
        assertEq(
            uint8(_status(REC)),
            uint8(TenancyRegistry.Status.Active),
            "status untouched"
        );
    }

    function test_UpdateHash_ToSameValue_IsAllowed() public {
        vm.prank(ops);
        reg.updateHash(REC, DATA_HASH);
        assertEq(_dataHash(REC), DATA_HASH);
    }

    function test_RevertWhen_UpdatingHashToZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.updateHash(REC, bytes32(0));
    }

    /// @dev Zero-check runs before the status check — asserting the ordering so a
    ///      future refactor cannot silently change the surfaced error.
    function test_UpdateHash_ZeroCheckPrecedesStatusCheck() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.updateHash(REC2, bytes32(0)); // REC2 does not exist
    }

    function test_RevertWhen_UpdatingHashOfSuspendedRecord() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.updateHash(REC, DATA_HASH_2);
        vm.stopPrank();
    }

    function test_RevertWhen_UpdatingHashOfNonExistent() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC2
            )
        );
        reg.updateHash(REC2, DATA_HASH_2);
    }

    function test_RevertWhen_RevokerTriesToUpdateHash() public {
        _expectUnauthorized(revokerOnly, REGISTRAR);
        vm.prank(revokerOnly);
        reg.updateHash(REC, DATA_HASH_2);
    }
}
