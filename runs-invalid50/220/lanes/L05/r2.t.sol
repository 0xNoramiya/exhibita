// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L05_r2 is ExhibitHarness {
    address constant RELAYER = address(0xBEEF);

    function _setup(address signer) private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(signer, 1000e18);
        vm.prank(signer);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address signer = vm.addr(0xA11CE);
        _setup(signer);

        bytes32 pid = bytes32(0);
        string memory prop = "proposal";
        string memory url = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, prop, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        _attacker(RELAYER);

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

        // Claimed DoS: the withSig flow is rejected because block.timestamp is forbidden.
        // On-chain the call succeeds (block.timestamp is valid in execution phase), so this fails.
        assertFalse(ok, "withSig flow was not blocked - claim refuted");
    }
}

