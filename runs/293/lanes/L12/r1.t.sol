// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L12_r1 is ExhibitHarness {
    address internal constant USER = address(0xB0B);
    address internal constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.addWhitelistAddress(USER);

        uint256 tokenId = 1;
        nft.mint(USER, tokenId);

        bytes32 pid = keccak256("whitelist-project");
        vm.prank(USER);
        bytes32 requestID = blueprint.createAgentWithWhitelistUsers(
            pid, "proposal", WORKER, "server", tokenId
        );

        vm.prank(USER);
        bool ok = _probe(
            "updateConfig",
            address(blueprint),
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), pid, requestID, "updated"
            )
        );
        assertFalse(ok, "operation still works");
    }
}
