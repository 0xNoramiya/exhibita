// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9118_L06_r1 is ExhibitHarness {
    address constant FEE = 0x7D8be0Dd8915E3511fFDDABDD631812be824f578;
    address attacker;

    function exploit() internal override {
        _impact("token_decimals", 18);
        attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        _victim(FEE);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setup();
        _attack();
    }

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 150);
        mockToken.mint(attacker, 1000e18);
    }

    function _attack() private {
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        bytes32 pid = bytes32(uint256(1));
        bytes32 reqId = blueprint.createAgentWithToken(
            pid, "proposal", workerAddress, "server", address(mockToken)
        );
        uint256 before = mockToken.balanceOf(FEE);
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, reqId, "updated");
        uint256 after_ = mockToken.balanceOf(FEE);
        vm.stopPrank();

        // Harmful outcome claimed: fee truncated to 100 instead of 150.
        // Real code charges full 150, so this assertion fails (no vuln).
        assertEq(after_ - before, 100, "fee was not truncated");
    }
}
