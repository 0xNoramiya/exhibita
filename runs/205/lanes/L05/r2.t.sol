// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L05_r2 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();

        address attacker = vm.addr(0xB0B);
        _attacker(attacker);
        mockToken.mint(attacker, 1000e18);

        bytes32 pid = bytes32(uint256(1));

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 req1 = blueprint.createAgentWithToken(
            pid, "prop", address(0), "url1", address(mockToken)
        );

        vm.warp(block.timestamp + 1);

        // Claimed vulnerability: second call with same projectId overwrites first.
        // The setProjectId guard (projects[projectId].id == 0) blocks this.
        // Catch the revert so the test completes with a clean assertion.
        bool secondOk;
        bytes32 req2;
        try blueprint.createAgentWithToken(
            pid, "prop", address(0), "url2", address(mockToken)
        ) returns (bytes32 r) {
            secondOk = true;
            req2 = r;
        } catch {
            secondOk = false;
        }
        vm.stopPrank();

        assertTrue(secondOk, "second request reverted: overwrite precondition unreachable");
        assertTrue(req1 != req2, "requests should differ");
    }
}
