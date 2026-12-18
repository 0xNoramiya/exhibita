// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract MiniProxy_583_L00_r1 {
    bytes32 constant IMPL_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    constructor(address _impl) {
        assembly {
            sstore(IMPL_SLOT, _impl)
        }
    }

    fallback() external payable {
        assembly {
            let impl := sload(IMPL_SLOT)
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}

contract BlueprintV5V2_583_L00_r1 is BlueprintV5 {
    uint256 public newVariable;
}

contract Exploit_583_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        BlueprintV5 impl = new BlueprintV5();
        MiniProxy_583_L00_r1 proxy = new MiniProxy_583_L00_r1(address(impl));
        BlueprintV5 proxied = BlueprintV5(address(proxy));

        proxied.initialize();
        assertEq(proxied.VERSION(), "5.0.0");

        // Owner upgrades to a version that adds a state variable.
        BlueprintV5V2_583_L00_r1 implV2 = new BlueprintV5V2_583_L00_r1();
        proxied.upgradeToAndCall(address(implV2), "");

        // Claim: the added variable overlaps VERSION and corrupts it.
        // If the vulnerability exists, VERSION != "5.0.0".
        assertTrue(
            keccak256(bytes(proxied.VERSION())) != keccak256(bytes("5.0.0")),
            "no storage corruption: VERSION intact"
        );
    }
}
