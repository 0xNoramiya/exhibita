// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9111_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("front_run", 1);
        _impact("victim_signature", 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address victim = address(0xBEEF);
        uint256 amount = 100e18;
        mockToken.mint(victim, amount);

        vm.prank(victim);
        mockToken.approve(address(blueprint), amount);

        // Report claims userTopUp reverts due to EIP-2612 permit nonce reuse.
        // But payWithERC20 only calls safeTransferFrom; no permit() exists in the protocol.
        vm.prank(victim);
        vm.expectRevert("permit: nonce already used");
        blueprint.userTopUp(address(mockToken), amount);
    }
}
