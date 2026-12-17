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
)

CONTESTS = {c.name: c for c in [CRESTAL]}


def get(name: str) -> Contest:
    try:
        return CONTESTS[name]
    except KeyError:
        raise SystemExit(f"unknown contest {name!r}; known: {', '.join(CONTESTS)}")
