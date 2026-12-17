// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = makeAddr("relayer");
        address worker = makeAddr("worker");

        // --- admin/protocol setup through real calls ---
        MockERC721 nft = new MockERC721();
        nft.mint(signer, 0);
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(signer);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // --- whitelisted signer signs creation digest, relayer submits ---
        bytes32 pid = keccak256("project");
        string memory prop = "base64Proposal";
        string memory url = "https://app.crestal.network";
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, prop, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(relayer);
        bytes32 reqId = blueprint.createAgentWithWhitelistUsersWithSig(pid, prop, address(0), url, 0, sig);

        // --- worker picks up the request so status is no longer Issued ---
        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, reqId);

        // --- signer tries to update the deployment config directly ---
        vm.prank(signer);
        bool ok;
        try blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, reqId, "updatedConfig") {
            ok = true;
        } catch {
            ok = false;
        }

        assertFalse(ok, "signer updated config: deploymentOwners recorded correctly, no lock");
    }
}
