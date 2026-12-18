// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9113_L06b2_r3 is ExhibitHarness {
    MockERC20 internal usdc;
    address internal constant USER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);

        usdc = new MockERC20();
        _measureToken(address(usdc));
        _victim(USER);
        _attacker(USER);
        _protocol(address(blueprint));

        // Ordinary owner configuration: register a 6-decimal payment token and set a 1-token fee
        blueprint.addPaymentAddress(address(usdc));
        blueprint.setCreateAgentTokenCost(address(usdc), 1e18);

        // Victim has enough balance and approves the protocol (normal setup)
        usdc.mint(USER, 1_000_000e18);
        vm.startPrank(USER);
        usdc.approve(address(blueprint), type(uint256).max);

        uint256 beforeBal = usdc.balanceOf(USER);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            address(usdc)
        );
        uint256 afterBal = usdc.balanceOf(USER);
        vm.stopPrank();

        // Overcharge: 1e18 base units transferred instead of 1e6 (1 USDC)
        assertEq(beforeBal - afterBal, 1e18, "overcharge not 1e18");
    }
}

