// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title  TenancyRegistry — privacy-safe on-chain anchor for parking entitlements
/// @author Parking Solution Engineering
/// @notice Anchors hashed parking-entitlement records, time-boxed delegations and
///         mutual-agreement hashes on-chain so that third parties can verify
///         entitlement status without trusting the operator's databas…//            invariants (status gating, window sanity, terminal revocation).
///         5. NO FUNDS: no payable functions, no receive/fallback. Balance is
///            permanently zero (INV-5).
///         6. NO PROXY: the contract is intentionally non-upgradeable. Migration
///            strategy is redeploy-and-re-anchor (PARK-HLD-001 §9).
///         Invariants INV-1..INV-7 referenced below are specified in PARK-SCS-001 §4
///         and enforced by the Foundry invariant suite in test/.
contract TenancyRegistry is AccessControl {
    // ---------------------------------------------------------------------
    // Roles
    // ---------------------------------------------------------------------

    /// @notice Role allowed to create and maintain records, delegations and
    ///         agreement anchors (operational KMS-held key).

    bytes32 public constant REGISTRAR_ROLE = keccak256("REGISTRAR_ROLE");

    /// @notice Role allowed to restrict access: suspend/reactivate/revoke records
    ///         and cancel delegations (operational KMS-held key).
    bytes32 public constant REVOKER_ROLE = keccak256("REVOKER_ROLE");

    // DEFAULT_ADMIN_ROLE (role management only) is held by the governance
    // multisig (Gnosis Safe 2-of-3). It holds no operational permissions.

    // ---------------------------------------------------------------------
    // Types
    // ---------------------------------------------------------------------

    /// @notice Lifecycle status of a record. `None` doubles as "does not exist".
    /// @dev    Allowed transitions (TL-03): Active→Suspended, Suspended→Active,
    ///         {Active,Suspended}→Revoked. Revoked is terminal (INV-3).

    enum Status {
        None,
        Active,
        Suspended,
        Revoked
    }

    /// @notice Delegation type flag, for the public audit trail only.
    enum DType {
        Free,
        Paid
    }

    /// @notice A hashed parking-entitlement record.
    /// @param dataHash keccak256("v1|" ‖ tenancyId ‖ sortedPlates ‖ expiry, salt);
    ///                 computed off-chain, opaque on-chain.
    /// @param expiry   Unix timestamp (seconds, UTC) equal to the tenancy end
    ///                 date. Monotonically non-decreasing (only `extend` mutates
    ///                 it, and only upward) — this monotonicity upholds INV-2.
    /// @param status   Current lifecycle status.

    struct Record {
        bytes32 dataHash;
        uint64 expiry;
        Status status;
    }

    /// @notice A time-boxed grant of a record's parking right to one guest.
    /// @param guestHash  keccak256("v1|" ‖ guestPlate, salt); opaque on-chain.
    /// @param start      Window start (inclusive), unix seconds.
    /// @param end        Window end (exclusive), unix seconds; `end <= record.expiry`
    ///                   is checked at creation and preserved by expiry monotonicity.
    /// @param dType      Free (Phase 2) or Paid (Phase 3) — audit trail only.
    /// @param pauseOwner If true, the operator's gate logic denies the owner's own
    ///                   vehicles while this delegation is live (informational
    ///                   on-chain; enforced off-chain at the gate).
    /// @param cancelled  Set once by {cancelDelegation}; never cleared.
    /// @param exists     Existence marker (guards duplicates, INV-4).
    struct Delegation {
        bytes32 guestHash;
        uint64 start;
        uint64 end;
        DType dType;
        bool pauseOwner;
        bool cancelled;
        bool exists;
    }

    // ---------------------------------------------------------------------
    // memory
    // ---------------------------------------------------------------------

    /// @notice recordId => Record. recordId = keccak256("rec|" ‖ internal UUID),
    ///         derived off-chain; non-enumerable by design (privacy).

    mapping(bytes32 recordId => Record record) public records;

    /// @notice recordId => delegationId => Delegation. Multiple delegations per
    ///         record are supported from day one (HLD AD-4).
    mapping(bytes32 recordId => mapping(bytes32 delegationId => Delegation delegation))
        public delegations;

    /// @notice agreementId => salted hash of the off-chain mutual-agreement
    ///         document (FSD MK-04). Write-once.
    mapping(bytes32 agreementId => bytes32 agreementHash) public agreements;

    // ---------------------------------------------------------------------
    // Events (one per mutation — INV-6: the event stream fully reconstructs state)
    // ---------------------------------------------------------------------

    /// @notice Emitted when a new record is anchored.
    event RecordRegistered(
        bytes32 indexed recordId,
        bytes32 dataHash,
        uint64 expiry
    );

    /// @notice Emitted on every status transition (suspend/reactivate/revoke).
    event RecordStatusChanged(bytes32 indexed recordId, Status newStatus);

    /// @notice Emitted when a record's expiry is extended.
    event RecordExtended(bytes32 indexed recordId, uint64 newExpiry);

    /// @notice Emitted when a record's data hash is recomputed (vehicle change).
    event RecordHashUpdated(bytes32 indexed recordId, bytes32 newDataHash);

    /// @notice Emitted when a delegation is created.
    event Delegated(
        bytes32 indexed recordId,
        bytes32 indexed delegationId,
        bytes32 guestHash,
        uint64 start,
        uint64 end,
        DType dType,
        bool pauseOwner
    );

    /// @notice Emitted when a delegation is cancelled.
    event DelegationCancelled(
        bytes32 indexed recordId,
        bytes32 indexed delegationId
    );

    /// @notice Emitted when a mutual-agreement hash is anchored.
    event AgreementAnchored(bytes32 indexed agreementId, bytes32 agreementHash);

    // ---------------------------------------------------------------------
    // Errors
    // ---------------------------------------------------------------------

    /// @notice A record with this id already exists (INV-4).
    error RecordAlreadyExists(bytes32 recordId);
    /// @notice The record does not exist or is not in the required status.
    error RecordNotActive(bytes32 recordId);
    /// @notice The record is not in the Suspended status.
    error RecordNotSuspended(bytes32 recordId);
    /// @notice The record is not in a revocable status (Active or Suspended).
    error RecordNotRevocable(bytes32 recordId);
    /// @notice `newExpiry` does not strictly extend the current expiry.
    error ExpiryNotExtended(
        bytes32 recordId,
        uint64 currentExpiry,
        uint64 newExpiry
    );
    /// @notice Delegation window invalid: requires end > start && end <= expiry (DG-02).
    error InvalidWindow(
        bytes32 recordId,
        uint64 start,
        uint64 end,
        uint64 recordExpiry
    );
    /// @notice A delegation with this id already exists for the record (INV-4).
    error DelegationAlreadyExists(bytes32 recordId, bytes32 delegationId);
    /// @notice The delegation does not exist.
    error DelegationNotFound(bytes32 recordId, bytes32 delegationId);
    /// @notice The delegation is already cancelled (explicit-revert semantics, T1.4).
    error DelegationAlreadyCancelled(bytes32 recordId, bytes32 delegationId);
    /// @notice An agreement hash is already anchored under this id (write-once).
    error AgreementAlreadyAnchored(bytes32 agreementId);
    /// @notice Zero value supplied where a non-zero value is required.
    error ZeroValue();

    // ---------------------------------------------------------------------
    // Constructor
    // ---------------------------------------------------------------------

    /// @param multisigAdmin  Governance multisig (Gnosis Safe). Receives
    ///                       DEFAULT_ADMIN_ROLE (role management ONLY).
    /// @param operationalKey KMS-held operational signer. Receives
    ///                       REGISTRAR_ROLE and REVOKER_ROLE.
    /// @dev   Reverts on zero addresses to prevent bricked deployments.
    constructor(address multisigAdmin, address operationalKey) {
        if (multisigAdmin == address(0) || operationalKey == address(0))
            revert ZeroValue();
        _grantRole(DEFAULT_ADMIN_ROLE, multisigAdmin);
        _grantRole(REGISTRAR_ROLE, operationalKey);
        _grantRole(REVOKER_ROLE, operationalKey);
    }

    // ---------------------------------------------------------------------
    // Record lifecycle (FSD TL rules)
    // ---------------------------------------------------------------------

    /// @notice Anchors a new entitlement record as Active.
    /// @dev    TL-01. Write-once per `_recordId` (INV-4): a revoked id can never be
    ///         re-registered; returning tenants receive a new id off-chain.
    ///         `expiry` MAY be in the past (record is then anchored but immediately
    ///         invalid) — the backend prevents this; the contract does not care.
    /// @param _recordId Off-chain-derived id, keccak256("rec|" ‖ UUID). Non-zero.
    /// @param _dataHash Salted record hash. Non-zero (a zero hash is almost
    ///                 certainly a backend bug; fail loudly).
    /// @param _expiry   Tenancy end date, unix seconds.

    function register(
        bytes32 _recordId,
        bytes32 _dataHash,
        uint64 _expiry
    ) external onlyRole(REGISTRAR_ROLE) {
        if (_recordId == bytes32(0) || _dataHash == bytes32(0))
            revert ZeroValue();
        if (records[_recordId].status != Status.None)
            revert RecordAlreadyExists(_recordId);
        records[_recordId] = Record({
            dataHash: _dataHash,
            expiry: _expiry,
            status: Status.Active
        });
        emit RecordRegistered(_recordId, _dataHash, _expiry);
    }

    /// @notice Temporarily disables a record (investigation, arrears, ...).
    /// @dev    TL-03: only Active → Suspended.
    function suspend(bytes32 recordId) external onlyRole(REVOKER_ROLE) {
        if (records[recordId].status != Status.Active)
            revert RecordNotActive(recordId);
        records[recordId].status = Status.Suspended;
        emit RecordStatusChanged(recordId, Status.Suspended);
    }

    /// @notice Re-enables a suspended record.
    /// @dev    TL-03: only Suspended → Active.
    function reactivate(bytes32 recordId) external onlyRole(REVOKER_ROLE) {
        if (records[recordId].status != Status.Suspended)
            revert RecordNotSuspended(recordId);
        records[recordId].status = Status.Active;
        emit RecordStatusChanged(recordId, Status.Active);
    }
    /// @notice Returns the record's data hash, expiry and active status.
    /// @dev    Convenience view for third-party verifiers. `active` is true iff
    ///         the record is in the Active status (INV-7) — it does not
    ///         check expiry, which is time-computed off-chain.

    function getRecord(
        bytes32 recordId
    ) external view returns (bytes32 dataHash, uint64 expiry, bool active) {
        Record memory r = records[recordId];
        return (r.dataHash, r.expiry, r.status == Status.Active);
    }

    /// @notice Permanently terminates a record.
    /// @dev    TL-03: {Active, Suspended} → Revoked. TERMINAL (INV-3): no function
    ///         transitions a record out of Revoked, and the id can never be reused.
    function revoke(bytes32 recordId) external onlyRole(REVOKER_ROLE) {
        Status s = records[recordId].status;
        if (s != Status.Active && s != Status.Suspended)
            revert RecordNotRevocable(recordId);
        records[recordId].status = Status.Revoked;
        emit RecordStatusChanged(recordId, Status.Revoked);
    }

    /// @notice Extends a record's expiry on tenancy renewal.
    /// @dev    TL-02. Strictly increasing (`newExpiry > current`) — expiry NEVER
    ///         decreases, which is what preserves INV-2 for existing delegations.
    ///         Shortening a tenancy is handled off-chain by cancelling affected
    ///         delegations (FSD EC-02); no shrink function exists by design.
    function extend(
        bytes32 recordId,
        uint64 newExpiry
    ) external onlyRole(REGISTRAR_ROLE) {
        Record storage r = records[recordId];
        if (r.status != Status.Active) revert RecordNotActive(recordId);
        if (newExpiry <= r.expiry)
            revert ExpiryNotExtended(recordId, r.expiry, newExpiry);
        r.expiry = newExpiry;
        emit RecordExtended(recordId, newExpiry);
    }

    /// @notice Updates the record hash after a linked-vehicle change.
    /// @dev    TL-05. Only the hash changes; status and expiry are untouched.
    function updateHash(
        bytes32 recordId,
        bytes32 newDataHash
    ) external onlyRole(REGISTRAR_ROLE) {
        if (newDataHash == bytes32(0)) revert ZeroValue();
        if (records[recordId].status != Status.Active)
            revert RecordNotActive(recordId);
        records[recordId].dataHash = newDataHash;
        emit RecordHashUpdated(recordId, newDataHash);
    }

    // ---------------------------------------------------------------------
    // Delegations (FSD DG rules — safety subset only; policy is off-chain)
    // ---------------------------------------------------------------------

    /// @notice Grants a record's parking right to one hashed guest for [start, end).
    /// @dev    Enforces ONLY the safety invariant DG-02 (end > start && end <=
    ///         record.expiry) and uniqueness (INV-4). Caps, overlap and monthly
    ///         limits are backend policy by design — do not flag their absence.
    ///         `start` MAY be in the past (backend clock skew tolerance); validity
    ///         checks are time-computed in {isGuestValid}.
    /// @param recordId     Parent record; must be Active.
    /// @param delegationId Off-chain-derived id, keccak256("del|" ‖ UUID). Non-zero.
    /// @param guestHash    Salted guest-plate hash. Non-zero.
    /// @param start        Window start (inclusive), unix seconds.
    /// @param end          Window end (exclusive), unix seconds.
    /// @param dType        Free or Paid (audit trail).
    /// @param pauseOwner   Informational flag consumed by the off-chain gate.

    function delegate(
        bytes32 recordId,
        bytes32 delegationId,
        bytes32 guestHash,
        uint64 start,
        uint64 end,
        DType dType,
        bool pauseOwner
    ) external onlyRole(REGISTRAR_ROLE) {
        if (delegationId == bytes32(0) || guestHash == bytes32(0))
            revert ZeroValue();
        Record storage r = records[recordId];
        if (r.status != Status.Active) revert RecordNotActive(recordId);
        if (end <= start || end > r.expiry)
            revert InvalidWindow(recordId, start, end, r.expiry);
        if (delegations[recordId][delegationId].exists) {
            revert DelegationAlreadyExists(recordId, delegationId);
        }
        delegations[recordId][delegationId] = Delegation({
            guestHash: guestHash,
            start: start,
            end: end,
            dType: dType,
            pauseOwner: pauseOwner,
            cancelled: false,
            exists: true
        });
        emit Delegated(
            recordId,
            delegationId,
            guestHash,
            start,
            end,
            dType,
            pauseOwner
        );
    }

    /// @notice Cancels a delegation (tenant request DG-09 or operator override DG-10).
    /// @dev    Explicit-revert semantics (decision T1.4): cancelling an
    ///         already-cancelled delegation reverts with
    ///         {DelegationAlreadyCancelled} so duplicate business actions are
    ///         surfaced, not silently absorbed. Cancellation of an EXPIRED
    ///         delegation is permitted (harmless; keeps ordering tolerant).
    ///         `cancelled` is never cleared — there is no un-cancel.
    function cancelDelegation(
        bytes32 recordId,
        bytes32 delegationId
    ) external onlyRole(REVOKER_ROLE) {
        Delegation storage d = delegations[recordId][delegationId];
        if (!d.exists) revert DelegationNotFound(recordId, delegationId);
        if (d.cancelled)
            revert DelegationAlreadyCancelled(recordId, delegationId);
        d.cancelled = true;
        emit DelegationCancelled(recordId, delegationId);
    }

    // ---------------------------------------------------------------------
    // Agreement anchoring (FSD MK-04)
    // ---------------------------------------------------------------------

    /// @notice Anchors the salted hash of an off-chain mutual-agreement document.
    /// @dev    Write-once per `agreementId` (INV-4). A zero hash is rejected so
    ///         that "anchored" is always distinguishable from "not anchored".
    function anchorAgreement(
        bytes32 agreementId,
        bytes32 agreementHash
    ) external onlyRole(REGISTRAR_ROLE) {
        if (agreementId == bytes32(0) || agreementHash == bytes32(0))
            revert ZeroValue();
        if (agreements[agreementId] != bytes32(0))
            revert AgreementAlreadyAnchored(agreementId);
        agreements[agreementId] = agreementHash;
        emit AgreementAnchored(agreementId, agreementHash);
    }

    // ---------------------------------------------------------------------
    // Public views (verification page / third-party verifiers)
    // ---------------------------------------------------------------------

    /// @notice True iff the record is Active and unexpired at the current block time.
    /// @dev    Pure read (INV-7). Used by the public verify page.
    function isRecordValid(bytes32 recordId) public view returns (bool) {
        Record memory r = records[recordId];
        return r.status == Status.Active && r.expiry > block.timestamp;
    }

    /// @notice True iff `guestHash` currently holds valid delegated access.
    /// @dev    DG-12, and INV-1 by construction: any non-valid record state makes
    ///         every guest of that record invalid ("the guest dies with the owner",
    ///         DG-11). Window is [start, end): start inclusive, end exclusive.
    function isGuestValid(
        bytes32 recordId,
        bytes32 delegationId,
        bytes32 guestHash
    ) external view returns (bool) {
        if (!isRecordValid(recordId)) return false;
        Delegation memory d = delegations[recordId][delegationId];
        return
            d.exists &&
            !d.cancelled &&
            d.guestHash == guestHash &&
            block.timestamp >= d.start &&
            block.timestamp < d.end;
    }
}
