// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L11b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: payment token with realistic create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        address feeWallet = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

        address victim = makeAddr("victim");
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        _victim(victim);
        _protocol(feeWallet);

        string memory prop = "base64Proposal";
        string memory url1 = "https://server1.example";
        string memory url2 = "https://server2.example";

        // Claim's exact precondition: same projectId, same proposal, different serverURL, same block.
        // Second call reverts at setProjectId, so the claimed overwrite path is unreachable.
        bytes32 pidA = keccak256("dup-project-A");
        vm.prank(victim);
        bytes32 req1 = blueprint.createAgentWithToken(pidA, prop, address(0), url1, address(mockToken));

        bool samePidOk;
        vm.prank(victim);
        try blueprint.createAgentWithToken(pidA, prop, address(0), url2, address(mockToken)) {
            samePidOk = true;
        } catch {}
        assertFalse(samePidOk, "same-projectId duplicate reverts; overwrite unreachable");

        // Closest reachable variant: same user, same block, same proposal, different serverURL,
        // fresh projectIds (the only way two paid requests can coexist).
        bytes32 pidB = keccak256("dup-project-B");
        vm.prank(victim);
        bytes32 req2 = blueprint.createAgentWithToken(pidB, prop, address(0), url2, address(mockToken));

        // Claimed harm: first requestID overwritten/collides so only one request is finalizable.
        // requestID hashes projectId, so no collision; both requests are independently finalizable.
        assertEq(req1, req2, "no requestID collision: claim's overwrite does not reproduce");

        address w = address(0xBEEF);
        vm.prank(w);
        bool ok1 = blueprint.submitDeploymentRequest(pidA, req1);
        vm.prank(w);
        bool ok2 = blueprint.submitDeploymentRequest(pidB, req2);
        assertTrue(ok1 && ok2, "both paid requests finalizable; no lost request");
    }
}
