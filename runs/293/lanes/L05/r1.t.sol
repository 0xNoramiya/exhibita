// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L05_r1 is ExhibitHarness {
    MockERC721 nft;
    address user = address(0xBEEF);
    address worker = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(user, 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        vm.prank(user);
        bytes32 req = blueprint.createAgentWithNFT(
            projectId, "proposal", address(0), "server", 1
        );

        vm.prank(worker);
        blueprint.submitDeploymentRequest(projectId, req);

        vm.prank(user);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), projectId, req, "newconfig"
            )
        );
        assertFalse(ok, "update should revert due to missing deploymentOwners");
    }
}
