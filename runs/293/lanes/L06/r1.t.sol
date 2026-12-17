// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";
import "../MockERC721.sol";

contract Exploit_293_L06_r1 is ExhibitHarness {
    address internal constant USER = address(0xBEEF);
    MockERC721 internal nft;
    bytes32 internal constant CONTROL_PID = bytes32(uint256(1));
    bytes32 internal constant WHITELIST_PID = bytes32(uint256(2));
    uint256 internal constant TOKEN_ID = 1;

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: NFT contract, mint NFT to user, whitelist user, enable payment token with zero costs
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(USER, TOKEN_ID);
        blueprint.addWhitelistAddress(USER);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // Control request via createAgentWithToken (ownership is set)
        vm.prank(USER);
        bytes32 controlReq = blueprint.createAgentWithToken(
            CONTROL_PID, "proposal", workerAddress, "server", address(mockToken)
        );

        // Probe before: update control request should succeed
        bytes memory dataBefore = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken), CONTROL_PID, controlReq, "newConfig"
        );
        vm.prank(USER);
        bool okBefore = _probe("updateConfig", address(blueprint), dataBefore);
        assertTrue(okBefore, "control update should succeed");

        // Whitelist request via createAgentWithWhitelistUsers
        vm.prank(USER);
        bytes32 wlReq = blueprint.createAgentWithWhitelistUsers(
            WHITELIST_PID, "proposal", workerAddress, "server", TOKEN_ID
        );

        // Probe after: update whitelist request should revert if ownership is missing
        bytes memory dataAfter = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken), WHITELIST_PID, wlReq, "newConfig"
        );
        vm.prank(USER);
        bool okAfter = _probe("updateConfig", address(blueprint), dataAfter);
        assertFalse(okAfter, "whitelist update should revert due to missing ownership");
    }
}
