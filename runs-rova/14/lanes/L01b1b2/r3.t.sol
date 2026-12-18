// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L01b1b2_r3 is ExhibitHarness {
    bytes32 constant WITHDRAWAL_ROLE = keccak256("WITHDRAWAL_ROLE");
    address constant NEW_MEMBER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);
        _attacker(testWithdrawalAddress);
        _protocol(address(launch));

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("grantRole(bytes32,address)")), WITHDRAWAL_ROLE, NEW_MEMBER
        );

        // Before: the withdrawal role holder can grant the role (self-administered).
        vm.prank(testWithdrawalAddress);
        bool okBefore = _probe("grant_withdrawal_role", address(launch), data);
        assertTrue(okBefore, "holder could not grant role before");

        // Attack: the withdrawal role holder is lost / renounces its role.
        vm.prank(testWithdrawalAddress);
        launch.renounceRole(WITHDRAWAL_ROLE, testWithdrawalAddress);

        // After: the admin (DEFAULT_ADMIN_ROLE) cannot recover the withdrawal role.
        vm.prank(admin.addr);
        bool okAfter = _probe("grant_withdrawal_role", address(launch), data);
        assertFalse(okAfter, "admin recovered withdrawal role");

        // Direct assertion of the mechanism: admin's grantRole reverts.
        vm.prank(admin.addr);
        (bool direct,) = address(launch).call(data);
        assertFalse(direct, "admin grantRole succeeded");
    }
}
