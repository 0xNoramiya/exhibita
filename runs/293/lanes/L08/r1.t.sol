// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = address(0xBEEF);
        uint256 tokenId = 777;

        MockERC721 nft = new MockERC721();
        nft.mint(signer, tokenId);

        // Admin setup: NFT contract and payment token with zero update cost.
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        bytes32 pid = keccak256("nft-withsig-project");
        string memory proposal = "base64Proposal";
        string memory serverURL = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Relayer submits the signed NFT agent creation.
        vm.prank(relayer);
        bytes32 requestID = blueprint.createAgentWithSigWithNFT(
            pid, proposal, workerAddress, serverURL, sig, tokenId
        );

        // Signer attempts to update the deployment config.
        vm.prank(signer);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken),
                pid,
                requestID,
                "updatedConfig"
            )
        );

        // Claimed vulnerability: update must revert because deploymentOwners is unset.
        assertFalse(ok, "update succeeded; deploymentOwners was set and no lock exists");
    }
}
