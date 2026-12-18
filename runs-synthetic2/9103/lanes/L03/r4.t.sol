// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9103_L03_r4 is ExhibitHarness {
    address attacker = makeAddr("attacker");
    address victim = makeAddr("victim");

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(attacker, 1000e18);
        mockToken.mint(victim, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupProtocol();

        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        address feeWallet = blueprint.feeCollectionWalletAddress();

        // Step 1: attacker is first depositor, tops up 1 wei
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // Step 2: attacker directly transfers X to fee wallet, inflating pool
        vm.prank(attacker);
        mockToken.transfer(feeWallet, 500e18);

        // Step 3: victim tops up a realistic amount V
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Step 4: attacker tries to extract via createAgentWithToken.
        // Claim: attacker's 1 "share" is backed by entire pool, so cost is paid
        // from inflated userTopUpMp credit and attacker's balance does not drop.
        // Actual: userTopUpMp is a simple accumulator (credit == 1 wei), and
        // createAgentWithToken pulls cost via transferFrom(msg.sender, feeWallet).
        uint256 attackerBefore = mockToken.balanceOf(attacker);
        vm.startPrank(attacker);
        bool ok;
        try blueprint.createAgentWithToken(
            keccak256("attacker-project"), "proposal", address(0), "https://server.example.com", address(mockToken)
        ) {
            ok = true;
        } catch {
            ok = false;
        }
        vm.stopPrank();
        uint256 attackerAfter = mockToken.balanceOf(attacker);

        // Harmful outcome (theft) requires: operation succeeds AND attacker's
        // balance does not decrease (paid from inflated credit).
        // If createAgentWithToken uses transferFrom, attackerAfter < attackerBefore
        // and this assertion fails, demonstrating the claimed theft is unreachable.
        assertTrue(
            ok && attackerAfter >= attackerBefore,
            "no theft: createAgentWithToken pulls via transferFrom, userTopUpMp not share-based"
        );
    }
}
