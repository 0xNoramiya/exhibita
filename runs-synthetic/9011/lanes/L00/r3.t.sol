// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_9011_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address maliciousNFT = address(0x1234);

        vm.recordLogs();
        // The test contract is the owner after initialize()
        blueprint.setNFTContractAddress(maliciousNFT);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        // No event is emitted by setNFTContractAddress
        assertEq(logs.length, 0, "event was emitted");
        assertEq(blueprint.nftContractAddress(), maliciousNFT, "nft contract not replaced");
    }
}
