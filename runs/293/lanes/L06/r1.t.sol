// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        uint256 tokenId = 1;

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(user, tokenId);

        blueprint.addWhitelistAddress(user);
        blueprint.addPaymentAddress(address(mockToken));

        string memory base64Proposal = "proposal";
        string memory serverURL = "https://example.com";

        vm.prank(user);
        bytes32 requestID = blueprint.createAgentWithWhitelistUsers(
            projectId, base64Proposal, workerAddress, serverURL, tokenId
        );

        vm.prank(user);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken),
                projectId,
                requestID,
                "newConfig"
            )
        );
        assertFalse(ok, "update should fail due to missing deployment owner");
    }
}
