// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_220_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin enables mockToken with zero cost for create/update.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = address(0xBEEF);
        _attacker(relayer);

        bytes32 pid = bytes32(uint256(0x1234));
        bytes32 reqId = _createRequest(signer, pid);

        string memory newConfig = "updatedConfig";
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, newConfig, "app.crestal.network");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        bool ok = _tryUpdate(relayer, pid, reqId, newConfig, sig);
        // Claim: Biconomy rejects this withSig flow due to block.timestamp.
        // If the call succeeds, the claimed DoS does not exist.
        assertFalse(ok, "withSig update succeeded; claimed block.timestamp DoS is false");
    }

    function _createRequest(address signer, bytes32 pid) private returns (bytes32 reqId) {
        vm.prank(signer);
        reqId = blueprint.createAgentWithToken(
            pid,
            "proposal",
            workerAddress,
            "server",
            address(mockToken)
        );
    }

    function _tryUpdate(
        address relayer,
        bytes32 pid,
        bytes32 reqId,
        string memory cfg,
        bytes memory sig
    ) private returns (bool ok) {
        vm.prank(relayer);
        (ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfigWithSig(address,bytes32,bytes32,string,bytes)",
                address(mockToken),
                pid,
                reqId,
                cfg,
                sig
            )
        );
    }
}
