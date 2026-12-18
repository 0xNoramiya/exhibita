// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9107_L11b2b3_r4 is ExhibitHarness {
    address private attacker;

    function exploit() internal override {
        attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);

        _setupPayment();
        _seedTopUp();
        _assertCannotWriteSlot();
    }

    function _setupPayment() private {
        // Normal owner configuration: enable the standard payment token and set its cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _seedTopUp() private {
        // Attacker (ordinary user) seeds userTopUpMp with 1 wei.
        mockToken.mint(attacker, 1);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), 1);
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), 1);
    }

    function _assertCannotWriteSlot() private {
        // Attacker attempts to write the colliding slot via the only public setter
        // that touches the relevant storage region. It is onlyOwner, so it must revert.
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("setCreateAgentTokenCost(address,uint256)")),
            address(mockToken),
            type(uint256).max
        );
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(data);
        assertFalse(ok, "attacker must not be able to write owner-only setter");
    }
}
