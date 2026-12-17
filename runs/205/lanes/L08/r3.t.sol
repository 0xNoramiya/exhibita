// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L08_r3 is ExhibitHarness {
    address victim = makeAddr("victim");
    address worker = makeAddr("worker");
    bytes32 pid1 = bytes32(0x2723a34e38d0f0aa09ce626f00aa23c0464b52c75516cf3203cc4c9afeaf2980);
    bytes32 pid2 = bytes32(0x2723a34e38d0f0aa09ce626f00aa23c0464b52c75516cf3203cc4c9afeaf2981);
    string prop = "base64ProposalAAA";
    string url1 = "https://server1.example";
    string url2 = "https://server2.example";

    function _setup() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        _victim(victim);
        _attacker(worker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
    }

    function exploit() internal override {
        _setup();

        // Request 1
        vm.prank(victim);
        bytes32 rid1 = blueprint.createAgentWithToken(pid1, prop, address(0), url1, address(mockToken));

        // Exact claimed precondition: second createAgent with the SAME projectId.
        // setProjectId has newProject modifier -> must revert, so no second request on pid1.
        vm.prank(victim);
        (bool okSamePid,) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.createAgentWithToken.selector, pid1, prop, address(0), url2, address(mockToken)
            )
        );
        assertFalse(okSamePid, "same-projectId reuse succeeded");

        // Closest realistic variant: same block, same user, same proposal, different serverURL,
        // different projectId (the only allowed path).
        vm.prank(victim);
        bytes32 rid2 = blueprint.createAgentWithToken(pid2, prop, address(0), url2, address(mockToken));

        // requestID includes projectId, so the two requests cannot collide.
        assertTrue(rid1 != rid2, "requestIDs collided");

        // Worker finalizes BOTH requests: neither is lost, both fees bought a usable request.
        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid1, rid1);
        vm.prank(worker);
        blueprint.submitProofOfDeployment(pid1, rid1, "proof1");

        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid2, rid2);
        vm.prank(worker);
        blueprint.submitProofOfDeployment(pid2, rid2, "proof2");

        assertEq(mockToken.balanceOf(victim), 800e18, "unexpected victim balance");
        // Both requests finalized -> no lost fees, claim not demonstrated.
    }
}
