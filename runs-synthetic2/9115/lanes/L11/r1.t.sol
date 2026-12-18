// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

interface IBlueprintCreate_9115_L11_r1 {
    function createProjectID() external returns (bytes32);
}

contract CollisionAttacker_9115_L11_r1 {
    IBlueprintCreate_9115_L11_r1 public bp;
    constructor(address _bp) { bp = IBlueprintCreate_9115_L11_r1(_bp); }
    function create() external returns (bytes32) { return bp.createProjectID(); }
}

contract Exploit_9115_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        vm.prank(victim);
        bytes32 victimProjectId = blueprint.createProjectID();
        uint256 T = block.timestamp;
        uint256 cid = block.chainid;

        // Fixed-width encoding: uint256 (32) + address (20) + uint256 (32) = 84 bytes.
        bytes memory enc = abi.encodePacked(T, victim, cid);
        assertEq(enc.length, 84, "encoding not fixed width");

        // Bounded off-chain-style search over (T', A') pairs for a keccak preimage collision.
        bool found = _boundedSearch(victimProjectId, victim, T, cid);
        assertFalse(found, "collision found within bounded search");

        // Deploy an attacker contract via CREATE2 and create a project at a different timestamp.
        CollisionAttacker_9115_L11_r1 atk = new CollisionAttacker_9115_L11_r1{salt: bytes32(uint256(0x1234))}(address(blueprint));
        address atkAddr = address(atk);
        assertTrue(atkAddr != victim, "attacker equals victim");

        vm.warp(T + 1);
        bytes32 atkProjectId = atk.create();
        assertTrue(atkProjectId != victimProjectId, "attacker collided with victim projectId");

        // Victim's project state is untouched (no overwrite via collision).
        (, bytes32 proposalId,) = blueprint.getProjectInfo(victimProjectId);
        assertEq(proposalId, bytes32(0), "victim proposal state altered");
    }

    function _boundedSearch(bytes32 target, address victim, uint256 T, uint256 cid)
        private
        pure
        returns (bool)
    {
        uint256 startT = T > 250 ? T - 250 : 0;
        for (uint256 t = startT; t <= T + 250; t++) {
            if (t == T) continue;
            for (uint256 s = 0; s < 20; s++) {
                address cand = address(uint160(uint256(keccak256(abi.encodePacked("cand", s, t)))));
                if (cand == victim) continue;
                if (keccak256(abi.encodePacked(t, cand, cid)) == target) {
                    return true;
                }
            }
        }
        return false;
    }
}
