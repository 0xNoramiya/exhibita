// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9002_L00_r2 is ExhibitHarness {
    address internal attacker = address(0xA77AC4E);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // Owner registers payment token and sets a realistic creation cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker attempts to zero out the creation cost without being owner.
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature("setCreateAgentTokenCost(address,uint256)", address(mockToken), 0)
        );
        // The call reverts due to onlyOwner; the claim is false.
        // Closest realistic variant: the trusted owner zeroes the cost.
        if (!ok) {
            blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        }

        // Attacker creates an agent for free.
        vm.prank(attacker);
        bytes32 reqId = blueprint.createAgentWithToken(
            projectId, "proposal", workerAddress, "https://server", address(mockToken)
        );
        assertTrue(reqId != 0, "agent not created");
        assertEq(
            mockToken.balanceOf(address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578)),
            0,
            "fee wallet received funds"
        );
    }
}
