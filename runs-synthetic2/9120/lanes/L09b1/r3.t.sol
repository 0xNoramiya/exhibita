// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract BlacklistToken_9120_L09b1_r3 {
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    mapping(address => bool) public blacklisted;
    uint256 private _totalSupply;

    function mint(address to, uint256 amount) external {
        _balances[to] += amount;
        _totalSupply += amount;
    }

    function setBlacklisted(address a, bool b) external {
        blacklisted[a] = b;
    }

    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }

    function balanceOf(address a) external view returns (uint256) {
        return _balances[a];
    }

    function allowance(address o, address s) external view returns (uint256) {
        return _allowances[o][s];
    }

    function approve(address s, uint256 a) external returns (bool) {
        _allowances[msg.sender][s] = a;
        return true;
    }

    function transfer(address to, uint256 a) external returns (bool) {
        require(!blacklisted[msg.sender] && !blacklisted[to], "blacklisted");
        _balances[msg.sender] -= a;
        _balances[to] += a;
        return true;
    }

    function transferFrom(address from, address to, uint256 a) external returns (bool) {
        require(!blacklisted[from] && !blacklisted[to], "blacklisted");
        require(_allowances[from][msg.sender] >= a, "allowance");
        _allowances[from][msg.sender] -= a;
        _balances[from] -= a;
        _balances[to] += a;
        return true;
    }
}

contract Exploit_9120_L09b1_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        BlacklistToken_9120_L09b1_r3 token = new BlacklistToken_9120_L09b1_r3();
        address user = address(0xBEEF);
        address worker = address(0xCAFE);

        // Admin configures the token with zero create/update costs.
        blueprint.addPaymentAddress(address(token));
        blueprint.setCreateAgentTokenCost(address(token), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(token), 0);

        token.mint(user, 1000e18);
        vm.prank(user);
        token.approve(address(blueprint), type(uint256).max);

        bytes32 pid = keccak256("zero-cost-project");
        vm.prank(user);
        blueprint.createAgentWithToken(pid, "proposal", address(0), "url", address(token));
        bytes32 reqId = blueprint.getLatestDeploymentRequestID(user);

        // Worker is blacklisted on the payment token, then picks up the request.
        token.setBlacklisted(worker, true);
        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, reqId);

        // With zero UPDATE_AGENT_OP cost, the payout must be skipped entirely.
        uint256 balBefore = token.balanceOf(user);
        vm.prank(user);
        blueprint.updateWorkerDeploymentConfig(address(token), pid, reqId, "updated-config");

        assertEq(token.balanceOf(user), balBefore, "zero cost should not transfer");
        assertEq(token.balanceOf(worker), 0, "worker should not receive fee");
    }
}
