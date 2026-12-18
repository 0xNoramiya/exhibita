// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../../src/BlueprintCore.sol";

contract AttackerCore_256_L00_r3 is BlueprintCore {
    function mutateOwnStorage(address token) external {
        whitelistUsers[address(this)] = Status.Issued;
        paymentAddressEnableMp[token] = true;
        paymentOpCostMp[token][CREATE_AGENT_OP] = 1;
        userTopUpMp[address(this)][token] = 1e18;
    }
}

contract Exploit_256_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: admin configures the real protocol
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker deploys a contract inheriting BlueprintCore
        AttackerCore_256_L00_r3 attacker = new AttackerCore_256_L00_r3();
        _attacker(address(attacker));

        // Attacker writes to its own inherited storage (separate storage slot)
        attacker.mutateOwnStorage(address(mockToken));

        // Prove the attacker's own storage was mutated (inheritance works)
        assertEq(
            uint256(attacker.whitelistUsers(address(attacker))),
            uint256(BlueprintCore.Status.Issued),
            "own storage not mutated"
        );

        // Attacker EOA calls a permissionless public function on the real protocol
        vm.prank(address(attacker));
        blueprint.createProjectIDAndProposalRequest(bytes32(uint256(1)), "base64", "url");

        // Harmful outcome assertion: if public mappings were writable by anyone,
        // the attacker would now be whitelisted in the REAL protocol.
        // This fails, disproving the claim.
        assertTrue(
            blueprint.isWhitelistUser(address(attacker)),
            "CLAIM FALSE: attacker not whitelisted in real protocol"
        );
    }
}

