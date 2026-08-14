// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title isRecordValid / isGuestValid — DG-11, DG-12, INV-1, INV-7
contract ViewsTest is BaseTest {
    uint64 internal constant WSTART = T0 + 1 days;
    uint64 internal constant WEND = T0 + 3 days;

    function setUp() public override {
        super.setUp();
        _register();
    }

    // =====================================================================
    // isRecordValid
    // =====================================================================

    function test_IsRecordValid_ActiveAndUnexpired() public view {
        assertTrue(reg.isRecordValid(REC));
    }

    function test_IsRecordValid_UnknownRecord() public view {
        assertFalse(reg.isRecordValid(REC2));
    }

    function test_IsRecordValid_Suspended() public {
        vm.prank(ops);
        reg.suspend(REC);
        assertFalse(reg.isRecordValid(REC));
    }

    function test_IsRecordValid_Revoked() public {
        vm.prank(ops);
        reg.revoke(REC);
        assertFalse(reg.isRecordValid(REC));
    }

    function test_IsRecordValid_OneSecondBeforeExpiry() public {
        vm.warp(EXPIRY - 1);
        assertTrue(reg.isRecordValid(REC));
    }

    /// @dev Comparison is strict (`expiry > block.timestamp`), so the expiry
    ///      second itself is already invalid. Boundary is closed on the left.
    function test_IsRecordValid_ExactlyAtExpiry_IsFalse() public {
        vm.warp(EXPIRY);
        assertFalse(reg.isRecordValid(REC), "expiry second is not valid");
    }

    function test_IsRecordValid_AfterExpiry() public {
        vm.warp(EXPIRY + 1);
        assertFalse(reg.isRecordValid(REC));
    }

    function test_IsRecordValid_ExtendRevivesExpiredRecord() public {
        vm.warp(EXPIRY + 1);
        assertFalse(reg.isRecordValid(REC));

        vm.prank(ops);
        reg.extend(REC, EXPIRY + 30 days);

        assertTrue(reg.isRecordValid(REC), "extend re-validates");
    }

    function test_IsRecordValid_SuspendReactivateRoundTrip() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        assertFalse(reg.isRecordValid(REC));
        reg.reactivate(REC);
        vm.stopPrank();
        assertTrue(reg.isRecordValid(REC));
    }

    // =====================================================================
    // isGuestValid — window boundaries [start, end)
    // =====================================================================

    function test_IsGuestValid_InsideWindow() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_ExactlyAtStart_IsTrue() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST), "start is inclusive");
    }

    function test_IsGuestValid_OneSecondBeforeStart_IsFalse() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART - 1);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_OneSecondBeforeEnd_IsTrue() public {
        _delegate(WSTART, WEND);
        vm.warp(WEND - 1);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_ExactlyAtEnd_IsFalse() public {
        _delegate(WSTART, WEND);
        vm.warp(WEND);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST), "end is exclusive");
    }

    function test_IsGuestValid_AfterEnd_IsFalse() public {
        _delegate(WSTART, WEND);
        vm.warp(WEND + 1);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    // --- identity / existence ------------------------------------------

    function test_IsGuestValid_UnknownDelegation() public {
        vm.warp(WSTART + 1 hours);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_WrongGuestHash() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);
        assertFalse(
            reg.isGuestValid(REC, DEL, GUEST2),
            "hash must match exactly"
        );
    }

    function test_IsGuestValid_ZeroGuestHash() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);
        assertFalse(reg.isGuestValid(REC, DEL, bytes32(0)));
    }

    function test_IsGuestValid_WrongRecordId() public {
        _register(REC2, EXPIRY);
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);
        assertFalse(reg.isGuestValid(REC2, DEL, GUEST));
    }

    function test_IsGuestValid_Cancelled() public {
        _delegate(WSTART, WEND);
        vm.prank(ops);
        reg.cancelDelegation(REC, DEL);

        vm.warp(WSTART + 1 hours);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    // --- INV-1 / DG-11: the guest dies with the owner -------------------

    function test_IsGuestValid_FalseWhenRecordSuspended() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST));

        vm.prank(ops);
        reg.suspend(REC);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_FalseWhenRecordRevoked() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);

        vm.prank(ops);
        reg.revoke(REC);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    function test_IsGuestValid_FalseWhenRecordExpired() public {
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            EXPIRY,
            TenancyRegistry.DType.Free,
            false
        );

        vm.warp(EXPIRY - 1);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST));

        vm.warp(EXPIRY);
        assertFalse(
            reg.isGuestValid(REC, DEL, GUEST),
            "record expiry gates the guest"
        );
    }

    /// @dev Guest validity returns after the owner's record is reactivated.
    function test_IsGuestValid_RecoversAfterReactivate() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);

        vm.startPrank(ops);
        reg.suspend(REC);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
        reg.reactivate(REC);
        vm.stopPrank();

        assertTrue(reg.isGuestValid(REC, DEL, GUEST));
    }

    /// @dev Cancelling one delegation must not affect a sibling.
    function test_IsGuestValid_SiblingDelegationUnaffectedByCancel() public {
        vm.startPrank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        reg.delegate(
            REC,
            DEL2,
            GUEST2,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        reg.cancelDelegation(REC, DEL);
        vm.stopPrank();

        vm.warp(WSTART + 1 hours);
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
        assertTrue(reg.isGuestValid(REC, DEL2, GUEST2));
    }

    /// @dev INV-7: views must not mutate state.
    function test_Views_AreSideEffectFree() public {
        _delegate(WSTART, WEND);
        vm.warp(WSTART + 1 hours);

        uint256 snap = vm.snapshotState();
        reg.isRecordValid(REC);
        reg.isGuestValid(REC, DEL, GUEST);
        assertTrue(vm.revertToState(snap));

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
        assertEq(_expiry(REC), EXPIRY);
    }
}
