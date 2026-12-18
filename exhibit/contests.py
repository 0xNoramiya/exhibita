"""Contest registry. Adding a contest means adding an entry here; nothing else is Crestal-specific."""

from __future__ import annotations

from dataclasses import dataclass, field


@dataclass(frozen=True)
class Contest:
    name: str
    code_repo: str
    code_commit: str  # audited commit, pinned
    judging_repo: str  # owner/name on GitHub
    judging_commit: str
    project_dir: str  # Foundry project inside the code repo
    in_scope: tuple[str, ...]
    # Canonical valid issues from the final report: label -> source issue number.
    valid_issues: dict[str, int] = field(default_factory=dict)
    # In-scope contract the lanes should attack by default (deployed in the base test).
    main_contract: str = ""
    # "test/File.t.sol::Contract" to pin the base test; empty = the test whose setUp deploys the most.
    base_test: str = ""
    # Contest-specific lines of the lane prompt (keys of swarm.PROMPT_DEFAULTS). Missing keys get the
    # generic wording.
    prompt_notes: dict[str, str] = field(default_factory=dict)
    # foundry.toml [profile.default] settings replaced in the sandbox build only.
    foundry_overrides: dict[str, str] = field(default_factory=dict)
    platform: str = "sherlock"


CRESTAL = Contest(
    name="crestal",
    code_repo="https://github.com/sherlock-audit/2025-03-crestal-network.git",
    # HEAD of the contest repo. Commits after 866ac3d ("Copy crestal-omni-contracts @ dc45e98")
    # only touch README.md, so the audited code (upstream dc45e98) is byte-identical here.
    code_commit="27a3c28155702b3a68f29347efedffb048010e33",
    judging_repo="sherlock-audit/2025-03-crestal-network-judging",
    judging_commit="41c2d501aff63ab4acdfad1699cacc0e8319c356",
    project_dir="crestal-omni-contracts",
    in_scope=(
        "src/Blueprint.sol",
        "src/BlueprintCore.sol",
        "src/BlueprintV5.sol",
        "src/EIP712.sol",
        "src/Payment.sol",
    ),
    valid_issues={"H-1": 260, "M-1": 205, "M-2": 225, "M-3": 391, "M-4": 467, "M-5": 509, "M-6": 576},
    main_contract="BlueprintV5",
    # The prompt as it was written while building on this contest.
    prompt_notes={
        "imports": '"../MockERC20.sol", "../MockERC721.sol" and "forge-std/..." files',
        "tokens": "mockToken is already registered",
        "bypass": '_bypass("nonWhitelistedCreatesAgent", address(blueprint), data)',
        "amounts": "costs of 100e18 with the\n  18-decimal mockToken",
        "normal_use": "the victim approving the protocol's payment token so the\n  protocol can charge fees during "
                      "normal agent creation/update is normal setup; being a worker, a\n  whitelisted user, an NFT owner "
                      "or a project creator is normal setup",
    },
)

# Held-out contest: added after the oracle, rule table and prompts were frozen on Crestal.
# Only the Solidity part of the scope (Launch.sol) is runnable; rova_sale.move is out of reach.
ROVA = Contest(
    name="rova",
    code_repo="https://github.com/sherlock-audit/2025-02-rova.git",
    code_commit="53fb6d71d253676bfbd00926e8f217f40c62d8c5",
    judging_repo="sherlock-audit/2025-02-rova-judging",
    judging_commit="1ff21b920ad77d9094bb359db9e9afaaf62eb9c8",
    project_dir="rova-contracts",
    in_scope=("src/Launch.sol", "src/Types.sol"),
    valid_issues={"M-1": 231, "M-2": 312},
    main_contract="Launch",
    # LaunchTestBase is abstract; of its concrete tests, Participate's setUp only deploys and funds,
    # like Crestal's base test. The others start from a group already in a later state.
    base_test="test/Launch.Participate.t.sol::LaunchParticipateTest",
    # Launch.sol needs via_ir (stack too deep on the legacy pipeline). With the optimizer on, every
    # lane batch took ~90 s to compile and a fixed-source rebuild ~390 s; off, the full build is ~85 s.
    # The optimizer does not change what the code does.
    foundry_overrides={"optimizer": "false"},
)

CONTESTS = {c.name: c for c in [CRESTAL, ROVA]}


def get(name: str) -> Contest:
    try:
        return CONTESTS[name]
    except KeyError:
        raise SystemExit(f"unknown contest {name!r}; known: {', '.join(CONTESTS)}")
