// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";
import {Handler} from "./Handler.sol";

/// @title Stateful invariants INV-1 .. INV-7
contract TenancyRegistryInvariants is Test {
    TenancyRegistry internal reg;
    Handler internal handler;

    address internal admin = address(0xA11CE);
    address internal ops = address(0x0B5);

    function setUp() public {
        vm.warp(1_800_000_000);
        reg = new TenancyRegistry(admin, ops);
        handler = new Handler(reg, ops);

        targetContract(address(handler));
        excludeSender(address(handler));
    }

    /// @dev INV-2, INV-3 and the "no resurrection" ghosts, accumulated inside
    ///      the handler after every single action.
    function invariant_GhostsAreClean() public view {
        assertEq(handler.ghostViolations(), 0, "ghost invariant violated");
    }

    /// @dev INV-5: the contract can never hold value.
    function invariant_ContractHoldsNoEther() public view {
        assertEq(address(reg).balance, 0);
    }

    /// @dev INV-1 / DG-11: a guest can never be valid while the owning record
    ///      is not — regardless of the delegation's own window.
    function invariant_GuestNeverOutlivesRecord() public view {
        uint256 n = handler.delegationCount();
        for (uint256 i; i < n; ++i) {
            Handler.DelKey memory k = handler.delKeyAt(i);
            if (!reg.isRecordValid(k.recordId)) {
                assertFalse(
                    reg.isGuestValid(k.recordId, k.delegationId, k.guestHash),
                    "INV-1: guest valid under invalid record"
                );
            }
        }
    }

    /// @dev INV-2: a delegation window is always contained by its record's
    ///      expiry. Enforced at creation and preserved because expiry only grows.
    function invariant_DelegationWindowWithinExpiry() public view {
        uint256 n = handler.delegationCount();
        for (uint256 i; i < n; ++i) {
            Handler.DelKey memory k = handler.delKeyAt(i);
            (, uint64 recExpiry, ) = reg.records(k.recordId);
            (, uint64 start, uint64 end, , , , ) = reg.delegations(
                k.recordId,
                k.delegationId
            );
            assertLt(start, end, "empty window persisted");
            assertLe(end, recExpiry, "INV-2: window exceeds record expiry");
        }
    }

    /// @dev A valid guest implies a valid record and an uncancelled, in-window
    ///      delegation — the full DG-12 predicate, checked from the outside.
    function invariant_GuestValidityImpliesFullPredicate() public view {
        uint256 n = handler.delegationCount();
        for (uint256 i; i < n; ++i) {
            Handler.DelKey memory k = handler.delKeyAt(i);
            if (reg.isGuestValid(k.recordId, k.delegationId, k.guestHash)) {
                assertTrue(
                    reg.isRecordValid(k.recordId),
                    "record must be valid"
                );

                (
                    ,
                    uint64 start,
                    uint64 end,
                    ,
                    ,
                    bool cancelled,
                    bool exists
                ) = reg.delegations(k.recordId, k.delegationId);
                assertTrue(exists);
                assertFalse(cancelled);
                assertGe(block.timestamp, start);
                assertLt(block.timestamp, end);
            }
        }
    }

    /// @dev INV-3: every record ever revoked stays Revoked, and no record
    ///      regresses to the None state.
    function invariant_StatusIsWellFormed() public view {
        uint256 n = handler.recordCount();
        for (uint256 i; i < n; ++i) {
            bytes32 id = handler.recordIds(i);
            (bytes32 dataHash, , TenancyRegistry.Status status) = reg.records(
                id
            );

            assertTrue(
                status != TenancyRegistry.Status.None,
                "record vanished"
            );
            assertTrue(dataHash != bytes32(0), "hash zeroed out");

            if (handler.everRevoked(id)) {
                assertEq(
                    uint8(status),
                    uint8(TenancyRegistry.Status.Revoked),
                    "INV-3: revoked is terminal"
                );
            }
        }
    }

    /// @dev Roles are immutable unless the admin acts; the handler never does.
    function invariant_RoleWiringUnchanged() public view {
        assertTrue(reg.hasRole(reg.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(reg.hasRole(reg.REGISTRAR_ROLE(), ops));
        assertTrue(reg.hasRole(reg.REVOKER_ROLE(), ops));
        assertFalse(reg.hasRole(reg.REGISTRAR_ROLE(), admin));
        assertFalse(reg.hasRole(reg.DEFAULT_ADMIN_ROLE(), ops));
    }

    function invariant_CallSummary() public view {
        console.log("register        ", handler.calls("register"));
        console.log("suspend         ", handler.calls("suspend"));
        console.log("reactivate      ", handler.calls("reactivate"));
        console.log("revoke          ", handler.calls("revoke"));
        console.log("extend          ", handler.calls("extend"));
        console.log("updateHash      ", handler.calls("updateHash"));
        console.log("delegate        ", handler.calls("delegate"));
        console.log("cancelDelegation", handler.calls("cancelDelegation"));
        console.log("anchorAgreement ", handler.calls("anchorAgreement"));
        console.log("warp            ", handler.calls("warp"));
    }
}
