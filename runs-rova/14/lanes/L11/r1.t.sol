// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_14_L11_r1 is ExhibitHarness {
    bytes32 constant WITHDRAWAL_ROLE = keccak256("WITHDRAWAL_ROLE");
    address constant HOLDER_NEW = address(0xBEEF);
    address constant ADMIN_NEW = address(0xF00D);
    address constant RANDOM = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupParticipation();

        // Probe: admin (no withdrawal role) cannot withdraw even 0
        _assertWithdrawReverts(admin.addr, 0, "admin withdraw(0) should revert");
        // Probe: random user cannot withdraw dust
        _assertWithdrawReverts(RANDOM, 1, "random withdraw(dust) should revert");

        // Sanity: the withdrawal role holder CAN grant the role (role admin is WITHDRAWAL_ROLE)
        vm.prank(testWithdrawalAddress);
        (bool okHolderGrant,) = address(launch).call(
            abi.encodeWithSignature("grantRole(bytes32,address)", WITHDRAWAL_ROLE, HOLDER_NEW)
        );
        assertTrue(okHolderGrant, "withdrawal role holder should be able to grant");

        // Core claim: admin cannot grant WITHDRAWAL_ROLE to recover
        vm.prank(admin.addr);
        (bool okGrant,) = address(launch).call(
            abi.encodeWithSignature("grantRole(bytes32,address)", WITHDRAWAL_ROLE, ADMIN_NEW)
        );
        assertFalse(okGrant, "admin should not be able to grant WITHDRAWAL_ROLE");
    }

    function _setupParticipation() private {
        _setupLaunchGroup();
        ParticipationRequest memory req = _createParticipationRequest();
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user1);
        currency.approve(address(launch), _getCurrencyAmount(req.launchGroupId, req.currency, req.tokenAmount));
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _assertWithdrawReverts(address caller, uint256 amount, string memory label) private {
        vm.prank(caller);
        (bool ok,) = address(launch).call(
            abi.encodeWithSignature("withdraw(address,uint256)", address(currency), amount)
        );
        assertFalse(ok, label);
    }
}
