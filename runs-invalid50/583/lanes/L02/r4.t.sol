// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {BlueprintV5} from "../src/BlueprintV5.sol";

// A new implementation version that adds a state variable, deployed by the owner
// via the real UUPS upgrade path. This is the closest realistic variant of the
// claim's "owner upgrades BlueprintCore to a new version that adds state".
contract BlueprintV6_583_L02_r4 is BlueprintV5 {
    uint256 public newVariable;

    function initializeV6() public reinitializer(6) {
        newVariable = 42;
    }
}

contract Exploit_583_L02_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        // Baseline: attacker creates a project before any upgrade.
        vm.prank(attacker);
        bytes32 pidBefore = blueprint.createProjectID();
        bytes32 expectedBefore =
            keccak256(abi.encodePacked(block.timestamp, attacker, block.chainid));
        assertEq(pidBefore, expectedBefore, "baseline derivation broken");

        // Owner performs a real UUPS upgrade to a version adding a state variable.
        BlueprintV6_583_L02_r4 impl = new BlueprintV6_583_L02_r4();
        blueprint.upgradeToAndCall(address(impl), abi.encodeCall(BlueprintV6_583_L02_r4.initializeV6, ()));

        // After the upgrade, check whether VERSION / projectId derivation got corrupted.
        string memory v = blueprint.VERSION();
        vm.prank(attacker);
        bytes32 pidAfter = blueprint.createProjectID();
        bytes32 expectedAfter =
            keccak256(abi.encodePacked(block.timestamp, attacker, block.chainid));

        // Harmful outcome per the claim: state corruption after upgrade.
        // If the layout is sound, these assertions fail -> no vulnerability.
        assertTrue(keccak256(bytes(v)) != keccak256(bytes("5.0.0")), "VERSION intact after upgrade");
        assertTrue(pidAfter != expectedAfter, "projectId derivation intact after upgrade");
    }
}
