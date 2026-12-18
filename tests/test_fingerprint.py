"""Toy example: reports with different wording collapse together when their exploits do the same
thing, and stay apart when they do different things even if their words overlap."""

from exhibit import fingerprint as fpm

# Same bug (arbitrary `from` in payWithERC20), three very different write-ups and exploit shapes.
A = fpm.Fingerprint("A", ["Payment:payWithERC20"], ["bp.addPaymentAddress", "bp.payWithERC20"], [])
B = fpm.Fingerprint("B", ["Payment:payWithERC20"], ["bp.payWithERC20"], [])
D = fpm.Fingerprint("D", ["Payment:payWithERC20"], ["bp.addPaymentAddress", "bp.createAgentWithToken", "bp.payWithERC20"],
                    ["blueprint.deploymentOwners", "blueprint.projects"])
# Different bug (signature replay on config update) that also moves tokens through payWithERC20.
C = fpm.Fingerprint("C", ["BlueprintCore:updateWorkerDeploymentConfigWithSig"],
                    ["bp.createAgentWithToken", "bp.updateWorkerDeploymentConfigWithSig", "bp.updateWorkerDeploymentConfigWithSig"],
                    ["blueprint.requestDeploymentStatus"])

TEXT = {
    "A": "Anyone can drain approved tokens because payWithERC20 is public and takes an arbitrary from address.",
    "B": "Griefing: a malicious party moves funds out of wallets that granted allowance, emptying user balances.",
    "D": "Front-running the agent creation transaction lets a bad actor take the allowance meant for fees.",
    "C": "Signature replay on updateWorkerDeploymentConfigWithSig drains tokens through payWithERC20 each time.",
}


def test_trace_clusters_by_behaviour():
    oc = fpm.cluster_traces([A, B, C, D], threshold=0.5)
    clusters = {k: sorted(v) for k, v in oc.clusters().items()}
    assert clusters == {"A": ["A", "B", "D"], "C": ["C"]}


def test_similarity_properties():
    assert fpm.similarity(A, A) == 1.0
    assert fpm.similarity(A, B) > fpm.similarity(A, C)
    assert fpm.similarity(A, C) < 0.5
    # fix location dominates: same calls but a different fix must not look identical
    A2 = fpm.Fingerprint("A2", ["BlueprintCore:createAgent"], A.calls, A.storage)
    assert fpm.similarity(A, A2) < 0.6


def test_text_baseline_is_fooled_by_wording():
    oc = fpm.cluster_text(["A", "B", "C", "D"], TEXT, threshold=0.15)
    clusters = oc.clusters()
    # the paraphrases B and D do not join A, while C (different bug, shared vocabulary) does
    assert "B" in clusters and "D" in clusters
    assert "C" in clusters["A"]


def test_online_assignment_reports_runner_up():
    oc = fpm.cluster_traces([A, C, B], threshold=0.5)
    a = oc.assignments[-1]
    assert a.canonical == "A" and a.runner_up[0] == "C"


def test_fix_location_keeps_only_functions_the_attacker_called():
    # #260's LLM fix moved payWithERC20's body into a helper and touched three neighbours on the way.
    fix = ["BlueprintCore:createAgent", "BlueprintCore:userTopUp", "Payment:payWithERC20"]
    assert fpm.fix_on_path(fix, ["blueprint.payWithERC20"]) == ["Payment:payWithERC20"]
    # bug in an internal function the trace does not show: nothing on the path, keep every changed function
    assert fpm.fix_on_path(["BlueprintCore:_whitelistCheck"], ["blueprint.createAgentWithWhitelistUsers"]) == ["BlueprintCore:_whitelistCheck"]
