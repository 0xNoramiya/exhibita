// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_273_L08_r1 is ExhibitHarness {
    event RequestProposal(bytes32 indexed projectID, address walletAddress, bytes32 indexed requestID, string base64RecParam, string serverURL);
    event RequestPrivateProposal(bytes32 indexed projectID, address walletAddress, address privateSolverAddress, bytes32 indexed requestID, string base64RecParam, string serverURL);
    event RequestPrivateDeployment(bytes32 indexed projectID, address walletAddress, address privateWorkerAddress, address solverAddress, bytes32 indexed requestID, string base64Proposal, string serverURL);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1); // admin configures payment token/cost as part of normal protocol setup

        // --- normal protocol setup by admin (deployer) ---
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = makeAddr("attacker");
        _attacker(attacker);

        // fund attacker and approve protocol to charge the create-agent fee (normal use)
        mockToken.mint(attacker, 1000e18);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("attacker-private-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://app.crestal.network";
        address privateSolver = makeAddr("privateSolver");

        // capture events around the private-worker agent creation
        vm.recordLogs();
        bytes32 reqId = blueprint.createAgentWithToken(pid, proposal, privateSolver, url, address(mockToken));
        Vm.Log[] memory entries = vm.getRecordedLogs();

        bool sawPrivateProposal = false;
        bool sawPrivateDeployment = false;
        for (uint256 i = 0; i < entries.length; i++) {
            if (entries[i].emitter == address(blueprint)) {
                if (entries[i].topics[0] == RequestPrivateProposal.selector) {
                    sawPrivateProposal = true;
                }
                if (entries[i].topics[0] == RequestPrivateDeployment.selector) {
                    sawPrivateDeployment = true;
                }
            }
        }
        vm.stopPrank();

        // The request was routed as a deployment request with the private worker,
        // never through the proposal path: RequestPrivateProposal is never emitted
        // and no solver-designating proposal request can be created.
        assertTrue(sawPrivateDeployment, "expected private deployment routing");
        assertTrue(sawPrivateProposal, "private proposal request never emitted: feature missing");
        assertTrue(reqId != bytes32(0), "no request created");
    }
}
