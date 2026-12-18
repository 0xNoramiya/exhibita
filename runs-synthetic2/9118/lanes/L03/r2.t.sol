// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9118_L03_r2 is ExhibitHarness {
    address constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 199);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE1);
        _attacker(attacker);
        _measureToken(address(mockToken));
        _protocol(address(blueprint));
        _victim(FEE_WALLET);

        _setup();

        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("project-199");
        vm.prank(attacker);
        blueprint.createAgentWithToken(pid, "proposal", address(0), "app.crestal.network", address(mockToken));

        uint256 paid = mockToken.balanceOf(FEE_WALLET);
        // The claim alleges division-before-multiplication truncation (199 -> 100).
        // The actual code charges the full configured cost with no normalization/division.
        // Assert the harmful outcome (truncation) so the test FAILS, confirming the claim is false.
        assertEq(paid, 100, "expected truncated fee of 100 (claim refuted: full 199 charged)");
    }
}
