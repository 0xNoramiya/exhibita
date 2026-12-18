// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_444_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        vm.deal(attacker, 10 ether);
        _attacker(attacker);

        address target = address(blueprint);
        assertEq(target.balance, 0, "contract already has ETH");

        vm.startPrank(attacker);

        (bool okEmpty,) = target.call{value: 1 ether}("");
        assertFalse(okEmpty, "empty calldata accepted ETH");

        (bool okUnknown,) = target.call{value: 1 ether}(abi.encodeWithSelector(bytes4(0xdeadbeef)));
        assertFalse(okUnknown, "unknown selector accepted ETH");

        (bool okCreate,) = target.call{value: 1 ether}(
            abi.encodeWithSelector(blueprint.createProjectID.selector)
        );
        assertFalse(okCreate, "createProjectID accepted ETH");

        (bool okProposal,) = target.call{value: 1 ether}(
            abi.encodeWithSelector(
                blueprint.createProjectIDAndProposalRequest.selector,
                bytes32(uint256(1)),
                "base64",
                "server"
            )
        );
        assertFalse(okProposal, "proposal request accepted ETH");

        (bool okTopUp,) = target.call{value: 1 ether}(
            abi.encodeWithSelector(blueprint.userTopUp.selector, address(mockToken), 100e18)
        );
        assertFalse(okTopUp, "userTopUp accepted ETH");

        vm.stopPrank();

        assertEq(target.balance, 0, "ETH reached contract");
    }
}
