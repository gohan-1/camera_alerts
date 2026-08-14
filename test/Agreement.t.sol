// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BaseTest} from "./BaseTest.sol";
import {TenancyRegistry} from "../src/TenancyRegistry.sol";

/// @title anchorAgreement() — FSD MK-04, write-once (INV-4)
contract AgreementTest is BaseTest {
    event AgreementAnchored(bytes32 indexed agreementId, bytes32 agreementHash);

    function test_Anchor_StoresHash() public {
        vm.expectEmit(true, true, true, true, address(reg));
        emit AgreementAnchored(AGREEMENT, AGREEMENT_HASH);

        vm.prank(registrarOnly);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);

        assertEq(reg.agreements(AGREEMENT), AGREEMENT_HASH);
    }

    function test_Anchor_UnknownIdReadsAsZero() public view {
        assertEq(reg.agreements(AGREEMENT), bytes32(0), "not anchored => zero");
    }

    function test_Anchor_IsIndependentOfRecords() public {
        vm.prank(ops);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);

        // No record exists; anchoring must not depend on one.
        assertEq(uint8(_status(REC)), uint8(TenancyRegistry.Status.None));
        assertEq(reg.agreements(AGREEMENT), AGREEMENT_HASH);
    }

    function test_Anchor_MultipleDistinctAgreements() public {
        bytes32 id2 = keccak256("agr|uuid-0002");
        bytes32 h2 = keccak256("v1|agreement-2|salt");

        vm.startPrank(ops);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
        reg.anchorAgreement(id2, h2);
        vm.stopPrank();

        assertEq(reg.agreements(AGREEMENT), AGREEMENT_HASH);
        assertEq(reg.agreements(id2), h2);
    }

    function test_RevertWhen_AgreementIdIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.anchorAgreement(bytes32(0), AGREEMENT_HASH);
    }

    /// @dev Zero hash rejected so "anchored" stays distinguishable from "absent".
    function test_RevertWhen_AgreementHashIsZero() public {
        vm.prank(ops);
        vm.expectRevert(TenancyRegistry.ZeroValue.selector);
        reg.anchorAgreement(AGREEMENT, bytes32(0));
    }

    function test_RevertWhen_ReAnchoringSameId() public {
        vm.startPrank(ops);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.AgreementAlreadyAnchored.selector,
                AGREEMENT
            )
        );
        reg.anchorAgreement(AGREEMENT, keccak256("v1|tampered|salt"));
        vm.stopPrank();

        assertEq(
            reg.agreements(AGREEMENT),
            AGREEMENT_HASH,
            "original preserved"
        );
    }

    function test_RevertWhen_ReAnchoringWithIdenticalHash() public {
        vm.startPrank(ops);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
        vm.expectRevert(
            abi.encodeWithSelector(
                TenancyRegistry.AgreementAlreadyAnchored.selector,
                AGREEMENT
            )
        );
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
        vm.stopPrank();
    }

    function test_RevertWhen_RevokerTriesToAnchor() public {
        _expectUnauthorized(revokerOnly, REGISTRAR);
        vm.prank(revokerOnly);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
    }

    function test_RevertWhen_StrangerTriesToAnchor() public {
        _expectUnauthorized(stranger, REGISTRAR);
        vm.prank(stranger);
        reg.anchorAgreement(AGREEMENT, AGREEMENT_HASH);
    }
}
