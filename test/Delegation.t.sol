// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title delegate / cancelDelegation — DG-02, DG-09, DG-10, INV-2, INV-4
contract DelegationTest is BaseTest {
    event Delegated(
        bytes32 indexed recordId,
        bytes32 indexed delegationId,
        bytes32 guestHash,
        uint64 start,
        uint64 end,
        TenancyRegistry.DType dType,
        bool pauseOwner
    );
    event DelegationCancelled(
        bytes32 indexed recordId,
        bytes32 indexed delegationId
    );

    uint64 internal constant WSTART = T0 + 1 days;
    uint64 internal constant WEND = T0 + 3 days;

    function setUp() public override {
        super.setUp();
        _register();
    }

    function _del(
        bytes32 recordId,
        bytes32 delegationId
    ) internal view returns (TenancyRegistry.Delegation memory d) {
        (
            bytes32 guestHash,
            uint64 start,
            uint64 end,
            TenancyRegistry.DType dType,
            bool pauseOwner,
            bool cancelled,
            bool exists
        ) = reg.delegations(recordId, delegationId);
        d = TenancyRegistry.Delegation(
            guestHash,
            start,
            end,
            dType,
            pauseOwner,
            cancelled,
            exists
        );
    }

    // =====================================================================
    // delegate — happy paths
    // =====================================================================

    function test_Delegate_StoresAllFields() public {
        vm.prank(registrarOnly);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Paid,
            true
        );

        TenancyRegistry.Delegation memory d = _del(REC, DEL);
        assertEq(d.guestHash, GUEST, "guestHash");
        assertEq(d.start, WSTART, "start");
        assertEq(d.end, WEND, "end");
        assertEq(uint8(d.dType), uint8(TenancyRegistry.DType.Paid), "dType");
        assertTrue(d.pauseOwner, "pauseOwner");
        assertFalse(d.cancelled, "cancelled must start false");
        assertTrue(d.exists, "exists");
    }

    function test_Delegate_EmitsDelegated() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit Delegated(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );

        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
    }

    /// @dev HLD AD-4: several concurrent delegations per record are supported.
    function test_Delegate_MultiplePerRecord() public {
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
            TenancyRegistry.DType.Paid,
            true
        );
        vm.stopPrank();

        assertTrue(_del(REC, DEL).exists);
        assertTrue(_del(REC, DEL2).exists);
        assertEq(_del(REC, DEL2).guestHash, GUEST2);
    }

    /// @dev Uniqueness is scoped per record, not global.
    function test_Delegate_SameDelegationIdUnderDifferentRecords() public {
        _register(REC2, EXPIRY);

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
            REC2,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();

        assertTrue(_del(REC, DEL).exists);
        assertTrue(_del(REC2, DEL).exists);
    }

    /// @dev Same guest may hold two separate delegations on the same record.
    function test_Delegate_SameGuestTwice_DifferentIds() public {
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
            GUEST,
            WEND,
            WEND + 1 days,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();

        assertEq(_del(REC, DEL2).guestHash, GUEST);
    }

    // --- window boundary cases (DG-02) ---------------------------------

    function test_Delegate_EndEqualToRecordExpiry_IsAllowed() public {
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
        assertEq(_del(REC, DEL).end, EXPIRY);
    }

    function test_Delegate_MinimalWindowOfOneSecond() public {
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WSTART + 1,
            TenancyRegistry.DType.Free,
            false
        );
        assertEq(_del(REC, DEL).end, WSTART + 1);
    }

    /// @dev Backend clock-skew tolerance: `start` in the past is intentional.
    function test_Delegate_StartInThePast_IsAllowed() public {
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            T0 - 10 days,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        assertEq(_del(REC, DEL).start, T0 - 10 days);
    }

    function test_Delegate_StartZero_IsAllowed() public {
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            0,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        assertEq(_del(REC, DEL).start, 0);
    }

    /// @dev Whole window already elapsed — anchoring is allowed, validity is not.
    function test_Delegate_FullyInThePast_IsAllowedButInvalid() public {
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            T0 - 10 days,
            T0 - 5 days,
            TenancyRegistry.DType.Free,
            false
        );
        assertFalse(reg.isGuestValid(REC, DEL, GUEST));
    }

    // =====================================================================
    // delegate — reverts
    // =====================================================================

    function test_RevertWhen_DelegationIdIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.delegate(
            REC,
            bytes32(0),
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
    }

    function test_RevertWhen_GuestHashIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.delegate(
            REC,
            DEL,
            bytes32(0),
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
    }

    function test_RevertWhen_DelegatingOnNonExistentRecord() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC2
            )
        );
        reg.delegate(
            REC2,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
    }

    function test_RevertWhen_DelegatingOnSuspendedRecord() public {
        vm.startPrank(ops);
        reg.suspend(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();
    }

    function test_RevertWhen_DelegatingOnRevokedRecord() public {
        vm.startPrank(ops);
        reg.revoke(REC);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordNotActive.selector,
                REC
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();
    }

    function test_RevertWhen_WindowIsEmpty_EndEqualsStart() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.InvalidWindow.selector,
                REC,
                WSTART,
                WSTART,
                EXPIRY
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WSTART,
            TenancyRegistry.DType.Free,
            false
        );
    }

    function test_RevertWhen_WindowIsInverted_EndBeforeStart() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.InvalidWindow.selector,
                REC,
                WEND,
                WSTART,
                EXPIRY
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WEND,
            WSTART,
            TenancyRegistry.DType.Free,
            false
        );
    }

    /// @dev INV-2: a guest can never outlive the record.
    function test_RevertWhen_WindowEndsAfterRecordExpiry() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.InvalidWindow.selector,
                REC,
                WSTART,
                EXPIRY + 1,
                EXPIRY
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            EXPIRY + 1,
            TenancyRegistry.DType.Free,
            false
        );
    }

    function test_RevertWhen_DuplicateDelegationId() public {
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
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.DelegationAlreadyExists.selector,
                REC,
                DEL
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST2,
            WSTART,
            WEND,
            TenancyRegistry.DType.Paid,
            true
        );
        vm.stopPrank();
    }

    /// @dev A cancelled delegation id is still taken — no resurrection by reuse.
    function test_RevertWhen_ReusingCancelledDelegationId() public {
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
        reg.cancelDelegation(REC, DEL);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.DelegationAlreadyExists.selector,
                REC,
                DEL
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();
    }

    function test_RevertWhen_RevokerTriesToDelegate() public {
        _expectUnauthorized(revokerOnly, REGISTRAR);
        vm.prank(revokerOnly);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            WEND,
            TenancyRegistry.DType.Free,
            false
        );
    }

    // =====================================================================
    // cancelDelegation
    // =====================================================================

    function test_Cancel_SetsFlagAndEmits() public {
        _delegate(WSTART, WEND);

        vm.expectEmit(true, true, true, true, address(reg));
        emit DelegationCancelled(REC, DEL);

        vm.prank(revokerOnly);
        reg.cancelDelegation(REC, DEL);

        TenancyRegistry.Delegation memory d = _del(REC, DEL);
        assertTrue(d.cancelled, "cancelled");
        assertTrue(d.exists, "exists must remain true");
        assertEq(d.guestHash, GUEST, "other fields untouched");
    }

    function test_Cancel_InvalidatesGuestImmediately() public {
        _delegate(T0 - 1 hours, T0 + 1 hours);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST), "valid before cancel");

        vm.prank(ops);
        reg.cancelDelegation(REC, DEL);

        assertFalse(reg.isGuestValid(REC, DEL, GUEST), "invalid after cancel");
    }

    /// @dev Cancelling an already-expired delegation is permitted (ordering tolerance).
    function test_Cancel_OfExpiredDelegation_IsAllowed() public {
        _delegate(WSTART, WEND);
        vm.warp(WEND + 1 days);

        vm.prank(ops);
        reg.cancelDelegation(REC, DEL);

        assertTrue(_del(REC, DEL).cancelled);
    }

    /// @dev Cancelling delegations of a revoked record stays possible for cleanup.
    function test_Cancel_OnRevokedRecord_IsAllowed() public {
        _delegate(WSTART, WEND);
        vm.startPrank(ops);
        reg.revoke(REC);
        reg.cancelDelegation(REC, DEL);
        vm.stopPrank();

        assertTrue(_del(REC, DEL).cancelled);
    }

    function test_RevertWhen_CancellingUnknownDelegation() public {
        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.DelegationNotFound.selector,
                REC,
                DEL
            )
        );
        reg.cancelDelegation(REC, DEL);
    }

    function test_RevertWhen_CancellingDelegationOfWrongRecord() public {
        _register(REC2, EXPIRY);
        _delegate(WSTART, WEND); // on REC only

        vm.prank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.DelegationNotFound.selector,
                REC2,
                DEL
            )
        );
        reg.cancelDelegation(REC2, DEL);
    }

    /// @dev Decision T1.4: duplicate business actions are surfaced, not absorbed.
    function test_RevertWhen_CancellingTwice() public {
        _delegate(WSTART, WEND);

        vm.startPrank(ops);
        reg.cancelDelegation(REC, DEL);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.DelegationAlreadyCancelled.selector,
                REC,
                DEL
            )
        );
        reg.cancelDelegation(REC, DEL);
        vm.stopPrank();
    }

    function test_RevertWhen_RegistrarTriesToCancel() public {
        _delegate(WSTART, WEND);

        _expectUnauthorized(registrarOnly, REVOKER);
        vm.prank(registrarOnly);
        reg.cancelDelegation(REC, DEL);
    }

    // =====================================================================
    // interaction with extend (INV-2 preservation)
    // =====================================================================

    /// @dev Extending never orphans an existing delegation: end <= expiry holds
    ///      before and after, because expiry only ever moves up.
    function test_ExtendAfterDelegate_PreservesWindowContainment() public {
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

        vm.prank(ops);
        reg.extend(REC, EXPIRY + 90 days);

        assertLe(_del(REC, DEL).end, _expiry(REC));
    }

    /// @dev After extension, a longer guest window becomes anchorable.
    function test_ExtendUnlocksLongerDelegationWindow() public {
        vm.startPrank(ops);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.InvalidWindow.selector,
                REC,
                WSTART,
                EXPIRY + 10 days,
                EXPIRY
            )
        );
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            EXPIRY + 10 days,
            TenancyRegistry.DType.Free,
            false
        );

        reg.extend(REC, EXPIRY + 30 days);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            WSTART,
            EXPIRY + 10 days,
            TenancyRegistry.DType.Free,
            false
        );
        vm.stopPrank();

        assertEq(_del(REC, DEL).end, EXPIRY + 10 days);
    }
}
