// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L08b1_r2 is ExhibitHarness {
    address constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address victim2 = address(0xF00D);
        address attacker = address(0xCAFE);
        _victim(victim);
        _victim(victim2);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Owner whitelists the payment token
        blueprint.addPaymentAddress(address(mockToken));

        // Both victims already hold pre-acquired tokens and approve the protocol
        mockToken.mint(victim, 1000e18);
        mockToken.mint(victim2, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim2);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker attempts MEV activity; there is no AMM swap in userTopUp,
        // so the victim's token outflow is fixed at the top-up amount.
        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"01");

        // First victim top-up: loss is exactly the top-up amount
        uint256 v1Before = mockToken.balanceOf(victim);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);
        assertEq(v1Before - mockToken.balanceOf(victim), 100e18, "victim1 lost more than topup");
        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), 100e18, "victim1 credit wrong");

        // Repeat with a second victim to show repeatability
        uint256 v2Before = mockToken.balanceOf(victim2);
        vm.prank(victim2);
        blueprint.userTopUp(address(mockToken), 50e18);
        assertEq(v2Before - mockToken.balanceOf(victim2), 50e18, "victim2 lost more than topup");
        assertEq(blueprint.userTopUpMp(victim2, address(mockToken)), 50e18, "victim2 credit wrong");

        // Attacker extracted nothing: no sandwich tax exists because the
        // transfer never touches a pool.
        assertEq(mockToken.balanceOf(attacker), 0, "attacker extracted tokens");
    }
}
