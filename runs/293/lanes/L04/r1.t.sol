// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_293_L04_r1 is ExhibitHarness {
    address constant USER = address(0xB0B);
    address constant WORKER = address(0xCAFE);
    bytes32 constant PROJECT_ID = bytes32(uint256(1));
    string constant PROPOSAL = "base64Proposal";
    string constant SERVER_URL = "https://example.com";
    string constant NEW_CONFIG = "newConfig";

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(USER);
        _attacker(USER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();
        _fundUser();

        vm.prank(USER);
        bytes32 requestID = blueprint.createAgentWithToken(
            PROJECT_ID, PROPOSAL, WORKER, SERVER_URL, address(mockToken)
        );

        bool updateSucceeded;
        vm.prank(USER);
        try blueprint.updateWorkerDeploymentConfig(
            address(mockToken), PROJECT_ID, requestID, NEW_CONFIG
        ) {
            updateSucceeded = true;
        } catch {
            updateSucceeded = false;
        }
        assertFalse(updateSucceeded, "update succeeded: deploymentOwners was set, no lock");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function _fundUser() private {
        mockToken.mint(USER, 1000e18);
        vm.prank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }
}
