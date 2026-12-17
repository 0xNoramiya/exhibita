// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_456_L09_r1 is ExhibitHarness {
    uint256 constant VICTIM_PK = 0xA11CE;
    address constant ATTACKER = address(0xBEEF);
    string constant UPDATED_CONFIG = "updatedConfig";
    string constant SERVER_URL = "app.crestal.network";

    function exploit() internal override {
        _setupPayment();
        address victim = vm.addr(VICTIM_PK);
        _fundAndApprove(victim);
        bytes32 reqId = _createAgent(victim);
        bytes memory sig = _signUpdate(reqId);
        _legitimateUpdate(victim, reqId, sig);

        _victim(victim);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        vm.prank(ATTACKER);
        vm.expectRevert("ERC20: transfer amount exceeds allowance");
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), projectId, reqId, UPDATED_CONFIG, sig
        );

        assertEq(mockToken.balanceOf(victim), 900e18, "victim balance should be 900e18");

        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_victim_extra_approval", 1);
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _fundAndApprove(address victim) private {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 100e18);
    }

    function _createAgent(address victim) private returns (bytes32) {
        vm.prank(victim);
        return blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            workerAddress,
            "serverURL",
            address(mockToken)
        );
    }

    function _signUpdate(bytes32 reqId) private returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, UPDATED_CONFIG, SERVER_URL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(VICTIM_PK, digest);
        return abi.encodePacked(r, s, v);
    }

    function _legitimateUpdate(address victim, bytes32 reqId, bytes memory sig) private {
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), projectId, reqId, UPDATED_CONFIG, sig
        );
    }
}
