// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract MockMultisigVictim_9008_L04_r1 {}

contract AttackerProxy_9008_L04_r1 {
    address public immutable blueprint;

    constructor(address _bp) {
        blueprint = _bp;
    }

    function spoof(
        bytes32 projectId,
        string memory base64Proposal,
        address privateWorkerAddress,
        string memory serverURL,
        uint256 tokenId
    ) external returns (bytes32) {
        (bool ok, bytes memory data) = blueprint.call(
            abi.encodeWithSignature(
                "createAgentWithWhitelistUsers(bytes32,string,address,string,uint256)",
                projectId,
                base64Proposal,
                privateWorkerAddress,
                serverURL,
                tokenId
            )
        );
        if (!ok) {
            assembly {
                revert(add(data, 32), mload(data))
            }
        }
        return abi.decode(data, (bytes32));
    }
}

contract Exploit_9008_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Owner whitelists a contract wallet (multisig-like victim) in Issued status.
        address contractVictim = address(new MockMultisigVictim_9008_L04_r1());
        blueprint.addWhitelistAddress(contractVictim);

        // Attacker deploys a forwarding proxy.
        AttackerProxy_9008_L04_r1 proxy = new AttackerProxy_9008_L04_r1(address(blueprint));
        address attacker = address(0xBEEF);
        _attacker(attacker);
        _victim(contractVictim);
        _protocol(address(blueprint));

        // Attacker EOA calls the proxy. tx.origin == attacker EOA, msg.sender == proxy.
        vm.prank(attacker);
        (bool ok,) = address(proxy).call(
            abi.encodeWithSignature(
                "spoof(bytes32,string,address,string,uint256)",
                projectId,
                "base64Proposal",
                address(0),
                "https://example.com",
                0
            )
        );

        // The bypass must fail: the whitelist check reads msg.sender (the proxy),
        // which is not whitelisted, and tx.origin can never equal the contract victim.
        assertFalse(ok, "bypass should fail when whitelisted victim is a contract");

        // Victim's whitelist status must remain Issued (1), not Pickup (2).
        uint256 status = uint256(blueprint.whitelistUsers(contractVictim));
        assertEq(status, 1, "contract victim should still be Issued");
    }
}
