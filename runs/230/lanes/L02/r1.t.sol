// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

// Minimal proxy that delegatecalls into the implementation
contract AttackerProxy_230_L02_r1 {
    address public impl;
    constructor(address i) { impl = i; }
    fallback() external payable {
        address target = impl;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let r := delegatecall(gas(), target, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch r case 0 { revert(0, returndatasize()) } default { return(0, returndatasize()) }
        }
    }
}

contract Exploit_230_L02_r1 is ExhibitHarness {
    address attacker = makeAddr("attacker");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // 1) Direct re-initialization of the already-initialized implementation by attacker
        bytes memory data = abi.encodeWithSelector(blueprint.initialize.selector);
        bool okDirect = _bypass("attackerReinitialize", address(blueprint), data);
        // reinitializer(5) should block this; if it succeeds, ownership was reset
        if (okDirect) {
            // assert harmful effect: attacker would now be able to take ownership path
            assertTrue(false, "attacker re-initialized implementation");
        }
        assertFalse(okDirect, "reinitializer guard failed");

        // 2) Attacker deploys own proxy pointing at implementation and initializes it
        vm.startPrank(attacker);
        AttackerProxy_230_L02_r1 proxy = new AttackerProxy_230_L02_r1(address(blueprint));
        (bool okProxy,) = address(proxy).call(data);
        vm.stopPrank();
        // Even if this succeeds, it only affects the attacker's own proxy storage.
        // Harmful outcome would be if the real protocol's owner changed:
        address realOwner = blueprint.owner();
        assertEq(realOwner, address(this), "protocol ownership stolen via proxy init");
        assertTrue(realOwner != attacker, "attacker became owner of real protocol");

        // Confirm real protocol still functions normally (no state reset / DoS)
        vm.prank(attacker);
        bytes32 pid = keccak256("attacker project");
        try blueprint.createProjectIDAndProposalRequest(pid, "param", "https://x") {
            // fine
        } catch {
            assertTrue(false, "protocol broken by attacker initialization attempts");
        }
    }
}
