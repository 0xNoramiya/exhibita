// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

// Token whose transferFrom returns false instead of reverting (claim's precondition).
contract FalseReturnToken_9015_L02_r4 {
    mapping(address => uint256) public balanceOf;

    function decimals() external pure returns (uint8) {
        return 18;
    }

    function transferFrom(address, address, uint256) external pure returns (bool) {
        return false;
    }

    function transfer(address, uint256) external pure returns (bool) {
        return false;
    }

    function approve(address, uint256) external pure returns (bool) {
        return true;
    }
}

contract Exploit_9015_L02_r4 is ExhibitHarness {
    function _setupPayment(address token) private {
        blueprint.addPaymentAddress(token);
        blueprint.setCreateAgentTokenCost(token, 100e18);
        blueprint.setUpdateCreateAgentTokenCost(token, 50e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        FalseReturnToken_9015_L02_r4 token = new FalseReturnToken_9015_L02_r4();
        _measureToken(address(token));
        _protocol(address(blueprint));

        address attacker = address(0xB0B);
        _attacker(attacker);

        _setupPayment(address(token));

        bytes32 pid = bytes32(uint256(1));
        string memory proposal = "base64Proposal";
        string memory url = "https://example.com";

        // Attack: try to create an agent without paying (false-returning token).
        // SafeERC20 detects the false return and reverts, so the payment gate holds.
        vm.startPrank(attacker);
        vm.expectRevert();
        blueprint.createAgentWithToken(pid, proposal, address(0), url, address(token));
        vm.stopPrank();

        // No agent was created: project does not exist, so a follow-up config
        // update (the claimed second stage) also cannot proceed unpaid.
        vm.startPrank(attacker);
        vm.expectRevert();
        blueprint.updateWorkerDeploymentConfig(
            address(token), pid, bytes32(uint256(2)), "updatedBase64Config"
        );
        vm.stopPrank();

        // Fee wallet received nothing and no request was recorded.
        assertEq(token.balanceOf(blueprint.feeCollectionWalletAddress()), 0, "fee wallet must remain unpaid");
        assertEq(blueprint.getLatestDeploymentRequestID(attacker), bytes32(0), "no request should exist");
    }
}

