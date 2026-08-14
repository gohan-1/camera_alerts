// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";
import {
    IAccessControl
} from "@openzeppelin/contracts/access/IAccessControl.sol";

/// @title Constructor, role wiring, governance separation, INV-5 (no funds)
contract DeploymentTest is BaseTest {
    // =====================================================================
    // Constructor
    // =====================================================================

    function test_Constructor_GrantsExpectedRoles() public view {
        assertTrue(reg.hasRole(ADMIN_ROLE, admin), "admin");
        assertTrue(reg.hasRole(REGISTRAR, ops), "ops registrar");
        assertTrue(reg.hasRole(REVOKER, ops), "ops revoker");
    }

    /// @dev The multisig holds role management ONLY — no operational power.
    function test_Constructor_AdminHasNoOperationalRoles() public view {
        assertFalse(reg.hasRole(REGISTRAR, admin));
        assertFalse(reg.hasRole(REVOKER, admin));
    }

    function test_Constructor_OpsIsNotAdmin() public view {
        assertFalse(
            reg.hasRole(ADMIN_ROLE, ops),
            "ops must not self-administer"
        );
    }

    function test_Constructor_RoleIdsAreCanonical() public view {
        assertEq(REGISTRAR, keccak256("REGISTRAR_ROLE"));
        assertEq(REVOKER, keccak256("REVOKER_ROLE"));
        assertEq(ADMIN_ROLE, bytes32(0));
    }

    function test_Constructor_BothRolesAdministeredByDefaultAdmin()
        public
        view
    {
        assertEq(reg.getRoleAdmin(REGISTRAR), ADMIN_ROLE);
        assertEq(reg.getRoleAdmin(REVOKER), ADMIN_ROLE);
    }

    function test_RevertWhen_MultisigAdminIsZero() public {
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        new TenancyRegistry(address(0), ops);
    }

    function test_RevertWhen_OperationalKeyIsZero() public {
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        new TenancyRegistry(admin, address(0));
    }

    function test_RevertWhen_BothAddressesZero() public {
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        new TenancyRegistry(address(0), address(0));
    }

    function test_Constructor_SameAddressForBothIsAllowed() public {
        TenancyRegistry r = new TenancyRegistry(ops, ops);
        assertTrue(r.hasRole(r.DEFAULT_ADMIN_ROLE(), ops));
        assertTrue(r.hasRole(r.REGISTRAR_ROLE(), ops));
    }

    // =====================================================================
    // Role administration
    // =====================================================================

    function test_Admin_CanGrantAndRevokeRegistrar() public {
        address newOps = makeAddr("newOps");

        vm.prank(admin);
        reg.grantRole(REGISTRAR, newOps);
        assertTrue(reg.hasRole(REGISTRAR, newOps));

        vm.prank(newOps);
        reg.register(REC, DATA_HASH, EXPIRY);

        vm.prank(admin);
        reg.revokeRole(REGISTRAR, newOps);
        assertFalse(reg.hasRole(REGISTRAR, newOps));

        _expectUnauthorized(newOps, REGISTRAR);
        vm.prank(newOps);
        reg.register(REC2, DATA_HASH, EXPIRY);
    }

    /// @dev Key-rotation drill: revoking the compromised ops key must fully
    ///      disarm it while the replacement key keeps working.
    function test_Admin_CanRotateCompromisedOperationalKey() public {
        _register();
        address freshKey = makeAddr("freshKey");

        vm.startPrank(admin);
        reg.revokeRole(REGISTRAR, ops);
        reg.revokeRole(REVOKER, ops);
        reg.grantRole(REGISTRAR, freshKey);
        reg.grantRole(REVOKER, freshKey);
        vm.stopPrank();

        _expectUnauthorized(ops, REVOKER);
        vm.prank(ops);
        reg.suspend(REC);

        vm.prank(freshKey);
        reg.suspend(REC);
        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.Suspended));
    }

    function test_RevertWhen_NonAdminGrantsRole() public {
        _expectUnauthorized(ops, ADMIN_ROLE);
        vm.prank(ops);
        reg.grantRole(REGISTRAR, stranger);
    }

    function test_RevertWhen_RegistrarTriesToGrantItself_Admin() public {
        _expectUnauthorized(registrarOnly, ADMIN_ROLE);
        vm.prank(registrarOnly);
        reg.grantRole(ADMIN_ROLE, registrarOnly);
    }

    function test_RenounceRole_Works() public {
        vm.prank(ops);
        reg.renounceRole(REGISTRAR, ops);

        assertFalse(reg.hasRole(REGISTRAR, ops));
        assertTrue(reg.hasRole(REVOKER, ops), "other role untouched");
    }

    function test_RevertWhen_RenouncingForAnotherAccount() public {
        vm.prank(admin);
        vm.expectRevert(IAccessControl.AccessControlBadConfirmation.selector);
        reg.renounceRole(REGISTRAR, ops);
    }

    // =====================================================================
    // INV-5: contract holds no funds
    // =====================================================================

    function test_RejectsPlainEtherTransfer() public {
        vm.deal(stranger, 1 ether);
        vm.prank(stranger);
        (bool ok, ) = address(reg).call{value: 1 ether}("");

        assertFalse(ok, "no receive/fallback => transfer must fail");
        assertEq(address(reg).balance, 0, "INV-5");
    }

    function test_RejectsEtherWithCalldata() public {
        vm.deal(ops, 1 ether);
        vm.prank(ops);
        (bool ok, ) = address(reg).call{value: 1 ether}(
            abi.encodeCall(reg.register, (REC, DATA_HASH, EXPIRY))
        );

        assertFalse(ok, "register is non-payable");
        assertEq(address(reg).balance, 0, "INV-5");
    }

    function test_UnknownSelectorReverts() public {
        (bool ok, ) = address(reg).call(abi.encodeWithSignature("nope()"));
        assertFalse(ok, "no fallback");
    }

    // =====================================================================
    // ERC-165
    // =====================================================================

    function test_SupportsIAccessControlInterface() public view {
        assertTrue(reg.supportsInterface(type(IAccessControl).interfaceId));
    }

    function test_DoesNotSupportRandomInterface() public view {
        assertFalse(reg.supportsInterface(0xdeadbeef));
    }
}
