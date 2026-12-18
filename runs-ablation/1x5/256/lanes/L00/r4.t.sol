// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../../src/BlueprintCore.sol";

contract AttackerCore_256_L00_r4 is BlueprintCore {
    function mutateOwnStorage(address token) external {
        whitelistUsers[address(this)] = Status.Issued;
        paymentAddressEnableMp[token] = true;
        paymentOpCostMp[token][CREATE_AGENT_OP] = 1;
        userTopUpMp[address(this)][token] = 1e18;
    }
}

contract Exploit_256_L00_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: admin configures the real protocol
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker deploys a contract inheriting BlueprintCore
        AttackerCore_256_L00_r4 attacker = new AttackerCore_256_L00_r4();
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

        // The claim is FALSE: public mappings in the live protocol are NOT writable
        // by arbitrary callers. Assert the negative to confirm the claim is invalid.
        assertFalse(
            blueprint.isWhitelistUser(address(attacker)),
            "CLAIM TRUE: attacker whitelisted in real protocol"
        );
        assertFalse(
            blueprint.paymentAddressEnableMp(address(attacker)),
            "CLAIM TRUE: attacker token enabled in real protocol"
        );
        assertEq(
            blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP()),
            100e18,
            "CLAIM TRUE: cost mutated in real protocol"
        );
    }
}
