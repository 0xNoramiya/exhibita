// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Claimed precondition: two createAgent/deployment requests in the same block,
        // same projectId and base64Proposal, different serverURLs.
        string memory prop = "base64Proposal";
        string memory url1 = "https://server1.example";
        string memory url2 = "https://server2.example";
        bytes32 pid = keccak256("dup-project");

        // First request (paid path via createAgentWithToken to involve fees)
        setupPayment();
        vm.startPrank(user);
        mockToken.approve(address(blueprint), type(uint256).max);
        bytes32 req1 = blueprint.createAgentWithToken(pid, prop, address(0), url1, address(mockToken));
        vm.stopPrank();

        // Claimed second request: same projectId, same block -> must succeed per claim.
        // In reality it reverts ("projectId already exists"), so the overwrite can never happen.
        bool secondOk;
        try blueprint.createAgentWithToken(pid, prop, address(0), url2, address(mockToken)) {
            secondOk = true;
        } catch {}
        assertFalse(secondOk, "same-projectId duplicate request unexpectedly succeeded");

        // Closest reachable variant: same user, same block, same proposal, fresh projectId.
        bytes32 pid2 = keccak256("dup-project-2");
        vm.startPrank(user);
        bytes32 req2 = blueprint.createAgentWithToken(pid2, prop, address(0), url2, address(mockToken));
        vm.stopPrank();

        // Claim: index hardcoded to 0 makes requestIDs collide/overwrite. projectId is in the hash,
        // so they differ and both requests remain independently finalizable (no lost paid request).
        assertEq(req1, req2, "no requestID collision: claimed overwrite does not reproduce");

        address w = address(0xBEEF);
        vm.startPrank(w);
        bool ok1 = blueprint.submitDeploymentRequest(pid, req1);
        bool ok2 = blueprint.submitDeploymentRequest(pid2, req2);
        blueprint.submitProofOfDeployment(pid, req1, "proof1");
        blueprint.submitProofOfDeployment(pid2, req2, "proof2");
        vm.stopPrank();
        assertTrue(ok1 && ok2, "both paid requests finalizable: no lost request");
    }

    address internal user = makeAddr("user");

    function setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(user, 1000e18);
        _victim(user);
        _attacker(user);
        _protocol(address(blueprint));
    }
}
