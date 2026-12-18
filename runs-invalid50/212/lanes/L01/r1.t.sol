// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_212_L01_r1 is ExhibitHarness {
    address internal constant USER = address(0xBEEF);
    uint256 internal constant COST = 100e18;
    bytes32 internal constant PROJECT_ID = bytes32(uint256(0x1234));

    function exploit() internal override {
        _victim(USER);
        _attacker(USER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        _configure();
        _fundAndApprove();

        uint256 beforeTopUp = mockToken.balanceOf(USER);
        _topUp();
        uint256 afterTopUp = mockToken.balanceOf(USER);
        _createAgent();
        uint256 afterCreate = mockToken.balanceOf(USER);

        assertEq(beforeTopUp - afterTopUp, COST, "topup not charged");
        assertEq(afterTopUp - afterCreate, COST, "create not charged");
        assertEq(blueprint.userTopUpMp(USER, address(mockToken)), COST, "topup credit was consumed");
        assertEq(mockToken.balanceOf(blueprint.feeCollectionWalletAddress()), 2 * COST, "fee wallet mismatch");
    }

    function _configure() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function _fundAndApprove() private {
        mockToken.mint(USER, 3 * COST);
        vm.prank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _topUp() private {
        vm.prank(USER);
        blueprint.userTopUp(address(mockToken), COST);
    }

    function _createAgent() private {
        vm.prank(USER);
        blueprint.createAgentWithToken(
            PROJECT_ID,
            "proposal",
            address(0),
            "https://example.com",
            address(mockToken)
        );
    }
}
