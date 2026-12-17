// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        MockERC721 nft = new MockERC721();
        nft.mint(attacker, 1);

        blueprint.setNFTContractAddress(address(nft));
        blueprint.addPaymentAddress(address(mockToken));

        bytes32 pid = keccak256("nft-proj");
        string memory proposal = "proposal";
        string memory url = "https://example.com";

        vm.prank(attacker);
        bytes32 requestID = blueprint.createAgentWithNFT(pid, proposal, address(0), url, 1);

        address worker = address(0xB0B);
        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, requestID);

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken),
                pid,
                requestID,
                "updated"
            )
        );
        assertFalse(ok, "update should fail due to missing deploymentOwners");
    }
}
