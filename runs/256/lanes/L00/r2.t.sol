// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../../src/BlueprintCore.sol";

contract ChildBlueprint_256_L00_r2 is BlueprintCore {
    function setWhitelist(address a) external {
        whitelistUsers[a] = Status.Issued;
    }
}

contract Exploit_256_L00_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        ChildBlueprint_256_L00_r2 child = new ChildBlueprint_256_L00_r2();

        vm.prank(attacker);
        child.setWhitelist(attacker);

        // The real deployed blueprint must be unaffected: public mapping is read-only.
        assertEq(
            uint256(blueprint.whitelistUsers(attacker)),
            uint256(BlueprintCore.Status.Issued),
            "public mapping getter is read-only; deployed instance unaffected"
        );
    }
}

