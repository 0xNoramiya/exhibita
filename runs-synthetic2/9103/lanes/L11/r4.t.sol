// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9103_L11_r4 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);
    address constant VICTIM = address(0xCAFE);

    function exploit() internal override {
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        address feeWallet = blueprint.feeCollectionWalletAddress();

        vm.startPrank(ATTACKER);
        mockToken.mint(ATTACKER, 1000e18);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.stopPrank();

        mockToken.mint(VICTIM, 1000e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 attackerBefore = mockToken.balanceOf(ATTACKER);

        // Attacker front-runs with 1 wei seed top-up (first depositor)
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 1);

        // Attacker inflates fee wallet pool with direct transfer
        vm.prank(ATTACKER);
        mockToken.transfer(feeWallet, 100e18);

        // Victim's top-up lands
        vm.prank(VICTIM);
        blueprint.userTopUp(address(mockToken), 1000e18);

        // Attacker attempts extraction via createAgentWithToken
        bytes32 pid = keccak256("attacker-project");
        vm.prank(ATTACKER);
        blueprint.createAgentWithToken(pid, "proposal", address(0), "url", address(mockToken));

        // Attacker attempts extraction via updateWorkerDeploymentConfig path:
        // create a deployment as victim, then attacker tries to update it (should fail ownership)
        bytes32 vpid = keccak256("victim-project");
        vm.prank(VICTIM);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(vpid, "proposal", "url");
        vm.prank(ATTACKER);
        try blueprint.updateWorkerDeploymentConfig(address(mockToken), vpid, reqId, "cfg") {
            // if it somehow succeeded, attacker paid 100e18 from own funds anyway
        } catch {}

        uint256 attackerAfter = mockToken.balanceOf(ATTACKER);

        // Claimed impact (fund_loss) does NOT materialize: userTopUpMp is a per-user
        // credit ledger, never used to settle operation costs, and there is no
        // withdrawal path reading the pooled fee-wallet balance. The attacker only
        // spent own funds (seed + direct transfer + own cost), so cannot profit.
        assertLe(attackerAfter, attackerBefore, "attacker profited: claim may be real");
    }
}
