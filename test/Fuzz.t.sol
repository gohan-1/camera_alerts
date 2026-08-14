// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title Property tests — behaviour that must hold for arbitrary inputs
contract FuzzTest is BaseTest {
    function testFuzz_Register_AnyNonZeroIdAndHash(
        bytes32 id,
        bytes32 hash_,
        uint64 expiry
    ) public {
        vm.assume(id != bytes32(0));
        vm.assume(hash_ != bytes32(0));

        vm.prank(ops);
        reg.register(id, hash_, expiry);

        assertEq(_dataHash(id), hash_);
        assertEq(_expiry(id), expiry);
        assertEq(uint8(_status(id)), uint8(TenancyRegistry.Status.Active));
    }

    function testFuzz_Register_IsWriteOnce(
        bytes32 id,
        bytes32 h1,
        bytes32 h2
    ) public {
        vm.assume(id != bytes32(0) && h1 != bytes32(0) && h2 != bytes32(0));

        vm.startPrank(ops);
        reg.register(id, h1, EXPIRY);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.RecordAlreadyExists.selector,
                id
            )
        );
        reg.register(id, h2, EXPIRY);
        vm.stopPrank();

        assertEq(_dataHash(id), h1, "first write wins");
    }

    /// @dev Only a strictly greater expiry is accepted; everything else reverts.
    function testFuzz_Extend_IsStrictlyMonotonic(uint64 e1, uint64 e2) public {
        vm.assume(e1 > 0);
        _register(REC, e1);

        vm.prank(ops);
        if (e2 > e1) {
            reg.extend(REC, e2);
            assertEq(_expiry(REC), e2);
        } else {
            vm.expectRevert(
                abi.encodeWithSelector(
                    TenancyRegistry.ExpiryNotExtended.selector,
                    REC,
                    e1,
                    e2
                )
            );
            reg.extend(REC, e2);
            assertEq(_expiry(REC), e1, "expiry never decreases");
        }
    }

    /// @dev The only window rule enforced on-chain is DG-02.
    function testFuzz_Delegate_WindowRule(uint64 start, uint64 end) public {
        _register();

        bool valid = end > start && end <= EXPIRY;

        vm.prank(ops);
        if (valid) {
            reg.delegate(
                REC,
                DEL,
                GUEST,
                start,
                end,
                TenancyRegistry.DType.Free,
                false
            );
            (, uint64 s, uint64 e, , , , bool exists) = reg.delegations(
                REC,
                DEL
            );
            assertTrue(exists);
            assertEq(s, start);
            assertEq(e, end);
        } else {
            vm.expectRevert(
                abi.encodeWithSelector(
                    TenancyRegistry.InvalidWindow.selector,
                    REC,
                    start,
                    end,
                    EXPIRY
                )
            );
            reg.delegate(
                REC,
                DEL,
                GUEST,
                start,
                end,
                TenancyRegistry.DType.Free,
                false
            );
        }
    }

    /// @dev isGuestValid is exactly the half-open interval [start, end).
    function testFuzz_IsGuestValid_MatchesHalfOpenInterval(
        uint64 start,
        uint64 end,
        uint64 nowTs
    ) public {
        start = uint64(bound(start, 0, EXPIRY - 2));
        end = uint64(bound(end, start + 1, EXPIRY - 1));
        nowTs = uint64(bound(nowTs, 1, EXPIRY - 1));

        _register();
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            start,
            end,
            TenancyRegistry.DType.Free,
            false
        );

        vm.warp(nowTs);

        bool expected = nowTs >= start && nowTs < end;
        assertEq(reg.isGuestValid(REC, DEL, GUEST), expected);
    }

    /// @dev INV-1: whatever the window, an invalid record kills every guest.
    function testFuzz_GuestDiesWithOwner(uint8 action, uint64 nowTs) public {
        _register();
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            0,
            EXPIRY,
            TenancyRegistry.DType.Free,
            false
        );

        action = uint8(bound(action, 0, 2));
        vm.startPrank(ops);
        if (action == 1) reg.suspend(REC);
        if (action == 2) reg.revoke(REC);
        vm.stopPrank();

        nowTs = uint64(bound(nowTs, 1, EXPIRY + 365 days));
        vm.warp(nowTs);

        if (!reg.isRecordValid(REC)) {
            assertFalse(reg.isGuestValid(REC, DEL, GUEST), "INV-1 violated");
        }
    }

    /// @dev Only the exact guest hash unlocks the delegation.
    function testFuzz_IsGuestValid_RejectsWrongHash(bytes32 wrong) public {
        vm.assume(wrong != GUEST);
        _register();
        vm.prank(ops);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            0,
            EXPIRY,
            TenancyRegistry.DType.Free,
            false
        );

        vm.warp(T0 + 1 days);
        assertTrue(reg.isGuestValid(REC, DEL, GUEST));
        assertFalse(reg.isGuestValid(REC, DEL, wrong));
    }

    function testFuzz_Agreement_IsWriteOnce(
        bytes32 id,
        bytes32 h1,
        bytes32 h2
    ) public {
        vm.assume(id != bytes32(0) && h1 != bytes32(0) && h2 != bytes32(0));

        vm.startPrank(ops);
        reg.anchorAgreement(id, h1);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.AgreementAlreadyAnchored.selector,
                id
            )
        );
        reg.anchorAgreement(id, h2);
        vm.stopPrank();

        assertEq(reg.agreements(id), h1);
    }

    /// @dev Anything without a role is fully powerless across the whole surface.
    function testFuzz_UnauthorizedCallerCannotMutate(address caller) public {
        vm.assume(
            caller != ops && caller != registrarOnly && caller != revokerOnly
        );
        vm.assume(caller != address(0));

        _register();

        vm.startPrank(caller);
        _expectUnauthorized(caller, REGISTRAR);
        reg.register(REC2, DATA_HASH, EXPIRY);

        _expectUnauthorized(caller, REVOKER);
        reg.suspend(REC);

        _expectUnauthorized(caller, REVOKER);
        reg.revoke(REC);

        _expectUnauthorized(caller, REGISTRAR);
        reg.extend(REC, EXPIRY + 1);

        _expectUnauthorized(caller, REGISTRAR);
        reg.updateHash(REC, DATA_HASH_2);

        _expectUnauthorized(caller, REGISTRAR);
        reg.delegate(
            REC,
            DEL,
            GUEST,
            T0,
            EXPIRY,
            TenancyRegistry.DType.Free,
            false
        );

        _expectUnauthorized(caller, REGISTRAR);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
        vm.stopPrank();

        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Active));
    }
}
