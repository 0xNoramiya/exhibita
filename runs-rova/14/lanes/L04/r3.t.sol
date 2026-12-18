// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L04_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupLaunchGroup();
        bytes32 wrole = launch.WITHDRAWAL_ROLE();

        // Pause the protocol as admin.
        vm.prank(admin.addr);
        launch.pause();

        // Admin attempts to recover the withdrawal role while paused.
        vm.prank(admin.addr);
        (bool okPaused,) = address(launch).call(
            abi.encodeWithSelector(launch.grantRole.selector, wrole, admin.addr)
        );
        assertFalse(okPaused, "admin unexpectedly granted withdrawal role while paused");

        // Unpause and retry: only_role evaluation is unaffected by pause state.
        vm.prank(admin.addr);
        launch.unpause();

        vm.prank(admin.addr);
        (bool okUnpaused,) = address(launch).call(
            abi.encodeWithSelector(launch.grantRole.selector, wrole, admin.addr)
        );
        assertFalse(okUnpaused, "admin unexpectedly granted withdrawal role after unpause");
    }
}
