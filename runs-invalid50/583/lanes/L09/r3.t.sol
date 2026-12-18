// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

// Hypothetical upgraded implementation that adds a new state variable
contract NewImpl_583_L09_r3 is BlueprintV5 {
    uint256 public newVariable; // added in the "upgrade"
}

contract Exploit_583_L09_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Owner deploys the upgraded implementation with an added variable
        NewImpl_583_L09_r3 newImpl = new NewImpl_583_L09_r3();

        // Owner (this contract) attempts the upgrade via UUPS
        // blueprint is deployed directly (not behind a proxy), so this is the
        // only real-call path to perform the claimed upgrade step.
        bool ok;
        try blueprint.upgradeTo(address(newImpl)) {
            ok = true;
        } catch {
            ok = false;
        }

        // If the upgrade somehow succeeded, write the NFT address and check
        // whether the newly added variable slot got corrupted.
        if (ok) {
            blueprint.setNFTContractAddress(address(0xdead));
            uint256 nv = NewImpl_583_L09_r3(address(blueprint)).newVariable();
            // Claim: newVariable aliases nftContractAddress slot -> corruption
            assertTrue(nv != 0, "no corruption: claim is false");
        } else {
            // No proxy exists: the claimed upgrade path is unreachable,
            // so the claimed storage collision cannot occur.
            assertTrue(false, "upgrade path unreachable; no storage gap issue demonstrable");
        }
    }
}
