// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L11_r1 is ExhibitHarness {
    MockERC721 internal nft;
    address internal user = address(0xB0B);
    address internal worker = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addPaymentAddress(address(mockToken));

        nft.mint(user, 1);

        // NFT path: deploymentOwners is set, update succeeds
        bytes32 nftProject = bytes32(uint256(1));
        vm.prank(user);
        bytes32 nftReq = blueprint.createAgentWithNFT(nftProject, "proposal", address(0), "url", 1);
        vm.prank(worker);
        blueprint.submitDeploymentRequest(nftProject, nftReq);
        vm.prank(user);
        blueprint.updateWorkerDeploymentConfig(address(mockToken), nftProject, nftReq, "config");

        // Direct path: deploymentOwners is not set, update reverts
        bytes32 directProject = bytes32(uint256(2));
        vm.prank(user);
        bytes32 directReq = blueprint.createProjectIDAndDeploymentRequest(directProject, "proposal", "url");
        vm.prank(worker);
        blueprint.submitDeploymentRequest(directProject, directReq);

        vm.expectRevert("Only deployment owner can update config");
        vm.prank(user);
        blueprint.updateWorkerDeploymentConfig(address(mockToken), directProject, directReq, "config");
    }
}
