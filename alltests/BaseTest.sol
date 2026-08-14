// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {TenancyRegistry} from "../../src/TenancyRegistry.sol";

/// @notice Shared fixture: deployed registry, labelled actors, canonical ids,
///         and small helpers so each test file only expresses its own intent.
abstract contract BaseTest is Test {
    TenancyRegistry internal reg;

    // --- actors ---------------------------------------------------------
    address internal admin; // DEFAULT_ADMIN_ROLE only (governance multisig)
    address internal ops; // REGISTRAR + REVOKER (KMS operational key)
    address internal registrarOnly; // REGISTRAR only  -> role separation tests
    address internal revokerOnly; // REVOKER only    -> role separation tests
    address internal stranger; // no roles

    // --- roles ----------------------------------------------------------
    bytes32 internal REGISTRAR;
    bytes32 internal REVOKER;
    bytes32 internal ADMIN_ROLE;

    // --- canonical fixtures ---------------------------------------------
    bytes32 internal constant REC = keccak256("rec|uuid-0001");
    bytes32 internal constant REC2 = keccak256("rec|uuid-0002");
    bytes32 internal constant DATA_HASH = keccak256("v1|tenancy|plates|expiry|salt");
    bytes32 internal constant DATA_HASH_2 = keccak256("v1|tenancy|newplates|expiry|salt");
    bytes32 internal constant DEL = keccak256("del|uuid-0001");
    bytes32 internal constant DEL2 = keccak256("del|uuid-0002");
    bytes32 internal constant GUEST = keccak256("v1|guestplate|salt");
    bytes32 internal constant GUEST2 = keccak256("v1|guestplate2|salt");
    bytes32 internal constant AGREEMENT = keccak256("agr|uuid-0001");
    bytes32 internal constant AGREEMENT_HASH = keccak256("v1|agreement-pdf|salt");

    /// @dev Fixed "now" so every window assertion is deterministic.
    uint64 internal constant T0 = 1_800_000_000; // 2027-01-15T08:00:00Z-ish
    uint64 internal constant EXPIRY = T0 + 365 days;

    function setUp() public virtual {
        admin = makeAddr("multisigAdmin");
        ops = makeAddr("operationalKey");
        registrarOnly = makeAddr("registrarOnly");
        revokerOnly = makeAddr("revokerOnly");
        stranger = makeAddr("stranger");

        vm.warp(T0);
        reg = new TenancyRegistry(admin, ops);

        REGISTRAR = reg.REGISTRAR_ROLE();
        REVOKER = reg.REVOKER_ROLE();
        ADMIN_ROLE = reg.DEFAULT_ADMIN_ROLE();

        // Split keys, so we can prove REGISTRAR cannot revoke and vice versa.
        vm.startPrank(admin);
        reg.grantRole(REGISTRAR, registrarOnly);
        reg.grantRole(REVOKER, revokerOnly);
        vm.stopPrank();

        vm.label(address(reg), "TenancyRegistry");
    }

    // ---------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------

    function _register(bytes32 id, uint64 expiry) internal {
        vm.prank(ops);
        reg.register(id, DATA_HASH, expiry);
    }

    function _register() internal {
        _register(REC, EXPIRY);
    }

    function _delegate(uint64 start, uint64 end) internal {
        vm.prank(ops);
        reg.delegate(REC, DEL, GUEST, start, end, TenancyRegistry.DType.Free, false);
    }

    function _status(bytes32 id) internal view returns (TenancyRegistry.Status s) {
        (, , s) = reg.records(id);
    }

    function _expiry(bytes32 id) internal view returns (uint64 e) {
        (, e, ) = reg.records(id);
    }

    function _dataHash(bytes32 id) internal view returns (bytes32 h) {
        (h, , ) = reg.records(id);
    }

    function _expectUnauthorized(address who, bytes32 role) internal {
        vm.expectRevert(
            abi.encodeWithSelector(
                IAccessControl.AccessControlUnauthorizedAccount.selector,
                who,
                role
            )
        );
    }
}
