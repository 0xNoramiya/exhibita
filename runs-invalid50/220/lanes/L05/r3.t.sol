// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L05_r3 is ExhibitHarness {
    address constant RELAYER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        // Admin configures a zero-cost payment token (value regime variation of the hypothesis)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        address signer = vm.addr(0xA11CE);
        bytes32 pid = projectId; // valid, non-zero projectId
        string memory prop = "proposal";
        string memory url = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, prop, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        _attacker(RELAYER);

        // Relayer submits the gasless withSig UserOperation; the claim says this is
        // rejected (DoS) because the code path uses block.timestamp.
        vm.prank(RELAYER);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createAgentWithTokenWithSig(bytes32,string,address,string,address,bytes)",
                pid,
                prop,
                address(0),
                url,
                address(mockToken),
                sig
            )
        );

        // If the claimed DoS existed, this call would be blocked. On-chain it executes
        // fine (block.timestamp is only restricted in ERC-4337 validation, not execution),
        // so this assertion fails and the claim is refuted by execution.
        assertFalse(ok, "claim refuted: withSig flow executed successfully on-chain");
    }
}
