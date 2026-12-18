// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9003_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);

        bytes32 pid = keccak256("overflow-poc-project");
        vm.startPrank(attacker);
        blueprint.createProjectIDAndDeploymentRequest(
            pid,
            "base64Proposal",
            "https://server.example"
        );
        vm.stopPrank();

        // Claim: totalDeploymentRequest++ wraps to 0 on overflow.
        // Solidity 0.8 checked arithmetic prevents this; counter is 1.
        assertEq(blueprint.totalDeploymentRequest(), 0, "counter did not wrap to zero");
    }
}
