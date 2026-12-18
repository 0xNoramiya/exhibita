// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9111_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_victim_signature", 1);

        address paymentAddr = address(mockToken);
        blueprint.addPaymentAddress(paymentAddr);
        blueprint.setCreateAgentTokenCost(paymentAddr, 100e18);

        address victim = address(0xBEEF);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        address attacker = address(0xCAFE);
        _attacker(attacker);

        // Probe 1: victim creates agent (must succeed)
        bytes32 pid1 = keccak256("project1");
        vm.prank(victim);
        bool ok1 = _probe(
            "createAgent",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createAgentWithToken,
                (pid1, "proposal1", address(0), "server", paymentAddr)
            )
        );
        assertTrue(ok1, "first probe failed");

        // Attacker front-runs copied permit — but payWithERC20 never calls permit,
        // so attacker cannot cause any DoS. Attacker makes a state-changing call anyway.
        vm.prank(attacker);
        blueprint.setWorkerPublicKey("attacker_key");

        // Probe 2: fresh victim call must succeed (no DoS)
        bytes32 pid2 = keccak256("project2");
        vm.prank(victim);
        bool ok2 = _probe(
            "createAgent",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createAgentWithToken,
                (pid2, "proposal2", address(0), "server", paymentAddr)
            )
        );

        // Assert claimed DoS — fails because payWithERC20 does not invoke permit
        assertFalse(ok2, "DoS did not occur");
    }
}
