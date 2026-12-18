// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_212_L00_r1 is ExhibitHarness {
    address internal attacker;
    bytes32 internal freshProjectId;

    function exploit() internal override {
        attacker = vm.addr(0xA11CE);
        freshProjectId = keccak256("exploit-project");

        _victim(attacker);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        _setupProtocol();

        mockToken.mint(attacker, 200e18);

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), 100e18);
        blueprint.userTopUp(address(mockToken), 100e18);
        mockToken.approve(address(blueprint), 200e18);
        blueprint.createAgentWithToken(
            freshProjectId,
            "test base64 proposal",
            workerAddress,
            "http://example.com",
            address(mockToken)
        );
        vm.stopPrank();

        assertEq(mockToken.balanceOf(attacker), 0, "attacker should have been charged twice");
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), 100e18, "top-up remains unused");
    }

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }
}
