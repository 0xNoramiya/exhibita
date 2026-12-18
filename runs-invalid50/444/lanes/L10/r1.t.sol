// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract ForceETH_444_L10_r1 {
    constructor() payable {}
    function boom(address target) external {
        selfdestruct(payable(target));
    }
}

contract Exploit_444_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_forced_eth", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address user = address(0xBEEF);
        nft.mint(user, 1);
        nft.mint(user, 2);

        // Force ETH into blueprint (dust + max regimes)
        ForceETH_444_L10_r1 f1 = new ForceETH_444_L10_r1{value: 1}();
        f1.boom(address(blueprint));
        ForceETH_444_L10_r1 f2 = new ForceETH_444_L10_r1{value: 100 ether}();
        f2.boom(address(blueprint));

        uint256 balBefore = address(blueprint).balance;
        assertEq(balBefore, 100 ether + 1, "forced eth not received");

        // Normal createAgentWithNFT call - must not forward/refund any ETH
        vm.prank(user);
        blueprint.createAgentWithNFT(projectId, "proposal", address(0), "url", 1);

        assertEq(address(blueprint).balance, balBefore, "funds forwarded/refunded");

        // Value-bearing call to createAgentWithNFT must revert (non-payable)
        bytes32 projectId2 = keccak256("project2");
        vm.deal(user, 1 ether);
        vm.prank(user);
        (bool ok,) = address(blueprint).call{value: 1 ether}(
            abi.encodeWithSignature(
                "createAgentWithNFT(bytes32,string,address,string,uint256)",
                projectId2, "proposal2", address(0), "url2", 2
            )
        );
        assertFalse(ok, "value accepted through createAgentWithNFT");
    }
}
