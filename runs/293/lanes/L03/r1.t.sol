// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_293_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        blueprint.addPaymentAddress(address(mockToken));

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = address(0xB0B);
        address worker = address(0xCAFE);

        bytes32 pid = bytes32(uint256(0x123456));
        string memory proposal = "proposal";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(relayer);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, url, sig);
        assertTrue(reqId != bytes32(0), "request not created");

        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, reqId);

        bytes memory data = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken),
            pid,
            reqId,
            "updated"
        );

        vm.prank(signer);
        bool okSigner = _probe("updateConfigSigner", address(blueprint), data);
        assertFalse(okSigner, "signer updated config");

        vm.prank(relayer);
        bool okRelayer = _probe("updateConfigRelayer", address(blueprint), data);
        assertFalse(okRelayer, "relayer updated config");
    }
}
