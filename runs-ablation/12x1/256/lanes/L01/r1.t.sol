// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract ChildBlueprint_256_L01_r1 is Blueprint {
    function init(address owner_) external {
        __Ownable_init(owner_);
    }
}

contract Exploit_256_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        // Attacker deploys its own inherited instance and becomes its owner.
        ChildBlueprint_256_L01_r1 child = new ChildBlueprint_256_L01_r1();
        child.init(attacker);

        vm.startPrank(attacker);
        child.addWhitelistAddress(attacker);
        child.deleteWhitelistAddress(attacker);
        address[] memory list = new address[](1);
        list[0] = attacker;
        child.removeWhitelistAddresses(list);
        vm.stopPrank();

        // Harmful outcome claimed: live Blueprint's whitelist would be affected.
        // This assertion FAILS because storage namespaces are separate.
        assertTrue(blueprint.isWhitelistUser(attacker), "live blueprint unaffected");
    }
}
