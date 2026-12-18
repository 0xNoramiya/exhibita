// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L05_r4 is ExhibitHarness {
    address constant RELAYER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        // Admin configures a zero-cost payment token (value regime of the hypothesis)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        string memory prop = "proposal";
        string memory url = "app.crestal.network";
        bytes32 pid = projectId;

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, prop, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        _attacker(RELAYER);

        // Relayer submits the gasless withSig UserOperation. The claim says the
        // bundler rejects it because the execution path reads block.timestamp.
        // On-chain, block.timestamp is not a forbidden opcode in execution (ERC-4337
        // only restricts it during validation simulation, and these functions are
        // never run in validation), so the call executes normally.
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

        // Assert the claimed DoS: the withSig flow must be blocked.
        // It is not — the call succeeds — so this assertion fails and the claim
        // is refuted by execution.
        assertFalse(ok, "claim refuted: withSig flow executed successfully on-chain");
    }
}
