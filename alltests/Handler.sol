// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {CommonBase} from "forge-std/Base.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {StdUtils} from "forge-std/StdUtils.sol";
import {TenancyRegistry} from "../../src/TenancyRegistry.sol";

/// @notice Drives the registry with bounded random actions and records ghost
///         state. Ghost violations are counted rather than asserted so that a
///         reverting action cannot roll the evidence back.
contract Handler is CommonBase, StdCheats, StdUtils {
    TenancyRegistry public reg;
    address public ops;

    bytes32[] public recordIds;

    struct DelKey {
        bytes32 recordId;
        bytes32 delegationId;
        bytes32 guestHash;
    }
    DelKey[] public delKeys;

    // --- ghosts ---------------------------------------------------------
    mapping(bytes32 => bool) public everRevoked;
    mapping(bytes32 => uint64) public maxExpirySeen;
    mapping(bytes32 => mapping(bytes32 => bool)) public everCancelled;

    uint256 public ghostViolations;

    // --- call counters (visible via invariant_CallSummary) ---------------
    mapping(bytes32 => uint256) public calls;

    constructor(TenancyRegistry _reg, address _ops) {
        reg = _reg;
        ops = _ops;
    }

    function recordCount() external view returns (uint256) {
        return recordIds.length;
    }

    function delegationCount() external view returns (uint256) {
        return delKeys.length;
    }

    function delKeyAt(uint256 i) external view returns (DelKey memory) {
        return delKeys[i];
    }

    // ---------------------------------------------------------------------
    // Actions
    // ---------------------------------------------------------------------

    function register(uint96 idSeed, uint64 expiryOffset) external {
        bytes32 id = keccak256(abi.encodePacked("rec|", idSeed));
        uint64 expiry = uint64(block.timestamp) + uint64(bound(expiryOffset, 1, 3650 days));

        vm.prank(ops);
        try reg.register(id, keccak256(abi.encodePacked("data|", idSeed)), expiry) {
            recordIds.push(id);
            maxExpirySeen[id] = expiry;
            calls["register"]++;
        } catch {}
        _sync();
    }

    function suspend(uint256 idx) external {
        if (recordIds.length == 0) return;
        bytes32 id = recordIds[idx % recordIds.length];
        vm.prank(ops);
        try reg.suspend(id) {
            calls["suspend"]++;
        } catch {}
        _sync();
    }

    function reactivate(uint256 idx) external {
        if (recordIds.length == 0) return;
        bytes32 id = recordIds[idx % recordIds.length];
        vm.prank(ops);
        try reg.reactivate(id) {
            calls["reactivate"]++;
        } catch {}
        _sync();
    }

    function revoke(uint256 idx) external {
        if (recordIds.length == 0) return;
        bytes32 id = recordIds[idx % recordIds.length];
        vm.prank(ops);
        try reg.revoke(id) {
            everRevoked[id] = true;
            calls["revoke"]++;
        } catch {}
        _sync();
    }

    function extend(uint256 idx, uint64 bump) external {
        if (recordIds.length == 0) return;
        bytes32 id = recordIds[idx % recordIds.length];
        (, uint64 current, ) = reg.records(id);
        uint64 newExpiry = current + uint64(bound(bump, 1, 365 days));

        vm.prank(ops);
        try reg.extend(id, newExpiry) {
            calls["extend"]++;
        } catch {}
        _sync();
    }

    function updateHash(uint256 idx, bytes32 h) external {
        if (recordIds.length == 0 || h == bytes32(0)) return;
        bytes32 id = recordIds[idx % recordIds.length];
        vm.prank(ops);
        try reg.updateHash(id, h) {
            calls["updateHash"]++;
        } catch {}
        _sync();
    }

    function delegate(uint256 idx, uint96 delSeed, uint64 startOff, uint64 dur) external {
        if (recordIds.length == 0) return;
        bytes32 id = recordIds[idx % recordIds.length];
        (, uint64 expiry, ) = reg.records(id);
        if (expiry <= block.timestamp + 2) return;

        bytes32 delId = keccak256(abi.encodePacked("del|", delSeed));
        bytes32 guest = keccak256(abi.encodePacked("guest|", delSeed));

        uint64 start = uint64(bound(startOff, block.timestamp, expiry - 2));
        uint64 end = uint64(bound(dur, start + 1, expiry));

        vm.prank(ops);
        try
            reg.delegate(
                id,
                delId,
                guest,
                start,
                end,
                TenancyRegistry.DType.Free,
                false
            )
        {
            delKeys.push(DelKey(id, delId, guest));
            calls["delegate"]++;
        } catch {}
        _sync();
    }

    function cancelDelegation(uint256 idx) external {
        if (delKeys.length == 0) return;
        DelKey memory k = delKeys[idx % delKeys.length];
        vm.prank(ops);
        try reg.cancelDelegation(k.recordId, k.delegationId) {
            everCancelled[k.recordId][k.delegationId] = true;
            calls["cancelDelegation"]++;
        } catch {}
        _sync();
    }

    function anchorAgreement(uint96 seed) external {
        bytes32 id = keccak256(abi.encodePacked("agr|", seed));
        vm.prank(ops);
        try reg.anchorAgreement(id, keccak256(abi.encodePacked("h|", seed))) {
            calls["anchorAgreement"]++;
        } catch {}
        _sync();
    }

    function warp(uint64 dt) external {
        vm.warp(block.timestamp + bound(dt, 1, 30 days));
        calls["warp"]++;
        _sync();
    }

    // ---------------------------------------------------------------------
    // Ghost synchronisation
    // ---------------------------------------------------------------------

    function _sync() internal {
        for (uint256 i; i < recordIds.length; ++i) {
            bytes32 id = recordIds[i];
            (, uint64 expiry, TenancyRegistry.Status status) = reg.records(id);

            // INV-2: expiry is monotonically non-decreasing.
            if (expiry < maxExpirySeen[id]) ghostViolations++;
            else maxExpirySeen[id] = expiry;

            // INV-3: Revoked is terminal.
            if (everRevoked[id] && status != TenancyRegistry.Status.Revoked) {
                ghostViolations++;
            }

            // A registered id is never observed back in the None state.
            if (status == TenancyRegistry.Status.None) ghostViolations++;
        }

        for (uint256 i; i < delKeys.length; ++i) {
            DelKey memory k = delKeys[i];
            (, , , , , bool cancelled, bool exists) = reg.delegations(
                k.recordId,
                k.delegationId
            );

            // Delegations are never deleted.
            if (!exists) ghostViolations++;

            // `cancelled` is never cleared — there is no un-cancel.
            if (everCancelled[k.recordId][k.delegationId] && !cancelled) {
                ghostViolations++;
            }
        }
    }
}
