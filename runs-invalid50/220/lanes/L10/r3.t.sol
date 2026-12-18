// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_220_L10_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        nft.mint(signer, 1);
        nft.mint(signer, 2);

        // Flow A: gasless-style call where msg.sender is a relayer (Biconomy smart-account path)
        bytes32 ridA = _agentWithSigViaRelayer(pk, signer, bytes32(uint256(0x1111)), "pA", 1);

        // Flow B: direct EOA call by the signer itself
        bytes32 ridB = _agentWithSigDirect(pk, signer, bytes32(uint256(0x2222)), "pB", 2);

        // Hypothesis: both succeed -> withSig path is NOT blocked, claim's all-flows DoS is too broad.
        assertTrue(ridA != 0, "relayed withSig flow blocked");
        assertTrue(ridB != 0, "direct withSig flow blocked");

        (BlueprintCore.Status stA,) = blueprint.requestDeploymentStatus(ridA);
        (BlueprintCore.Status stB,) = blueprint.requestDeploymentStatus(ridB);
        assertTrue(uint256(stA) != 0, "relayed request not registered");
        assertTrue(uint256(stB) != 0, "direct request not registered");
    }

    function _agentWithSigViaRelayer(
        uint256 pk,
        address signer,
        bytes32 pid,
        string memory proposal,
        uint256 tokenId
    ) private returns (bytes32) {
        string memory url = "app.crestal.network";
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        address relayer = address(0xB0B);
        _attacker(relayer);
        vm.prank(relayer);
        return blueprint.createAgentWithSigWithNFT(pid, proposal, address(0), url, abi.encodePacked(r, s, v), tokenId);
    }

    function _agentWithSigDirect(
        uint256 pk,
        address signer,
        bytes32 pid,
        string memory proposal,
        uint256 tokenId
    ) private returns (bytes32) {
        string memory url = "app.crestal.network";
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        vm.prank(signer);
        return blueprint.createAgentWithSigWithNFT(pid, proposal, address(0), url, abi.encodePacked(r, s, v), tokenId);
    }
}

