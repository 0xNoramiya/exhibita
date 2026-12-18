// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9118_L04_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);
    address constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _measureToken(address(mockToken));

        // Owner configures payment token and exact-multiple cost (200)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 200);

        // Attacker funds and approves
        mockToken.mint(ATTACKER, 1000e18);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker creates agent on a fresh project
        bytes32 pid = keccak256("control-exact-multiple");
        vm.prank(ATTACKER);
        blueprint.createAgentWithToken(pid, "proposal", address(0), "url", address(mockToken));

        // Control: exact multiple must be charged in full (no truncation)
        assertEq(mockToken.balanceOf(FEE_WALLET), 200, "full cost charged at exact multiple");
    }
}
