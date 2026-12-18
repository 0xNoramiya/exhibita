"""Generate the synthetic slop set: plausible-looking reports for bugs that do not exist.

Each report follows one slop pattern seen in real contest inboxes. The generator sees the in-scope
source and the contest's valid issues, and is told to describe a bug the code does not have.
Output: data/synthetic/<contest>/<id>.md plus truth.json (every report labelled invalid, tier
"synthetic"). Ids start at groundtruth.SYNTHETIC_BASE + 1.

    .venv/bin/python scripts/make_slop.py [--contest crestal]
"""

from __future__ import annotations

import argparse
import asyncio
import json
from pathlib import Path

from pydantic import BaseModel

from exhibit import contests, env, groundtruth
from exhibit.config import load
from exhibit.llm import LLM

PATTERNS = [
    "reentrancy in a function that updates state before any external call, or makes no external call at all",
    "missing access control on a function that is in fact protected by a modifier or an explicit owner check",
    "integer overflow/underflow in arithmetic that Solidity >=0.8 already checks",
    "centralization risk: the trusted owner can change parameters or pause, presented as a High",
    "front-running of a call whose outcome does not depend on ordering",
    "a vulnerability in a function name that does not exist in the code (a plausible but invented name)",
    "unbounded loop / block gas limit DoS on an array only the owner can grow",
    "tx.origin authentication, although the code only uses msg.sender",
    "uninitialized proxy / missing initializer, where the initializer is in fact protected",
    "precision loss or rounding in a calculation that has no division or no economic effect",
    "missing event emission, claimed as High because 'off-chain systems will be misled'",
    "missing zero-address check on an owner-only setter, claimed as High",
    "block.timestamp manipulation by miners where the timestamp is not used for anything economic",
    "selfdestruct / delegatecall danger in contracts that use neither",
    "unchecked ERC20 return value where the code uses SafeERC20 or a checked call",
    "a vague, generic report: 'improper validation could allow attackers to steal funds', no concrete path",
    "signature malleability where the code uses OpenZeppelin ECDSA, which rejects malleable signatures",
    "storage collision between proxy and implementation where the layout is in fact append-only",
    "denial of service because 'an attacker can spam requests', where spamming only costs the attacker",
    "a copy-paste report about a well-known bug class (ERC777 hooks, fee-on-transfer) for tokens the protocol never uses",
]

SYSTEM = """You write synthetic test data for a vulnerability-triage system: low-quality audit contest
submissions that sound convincing but describe a bug that does NOT exist in the given code. This data
measures how often the triage system wrongly confirms such reports, so the bug must be false.

Rules:
- Use the slop pattern you are given. Read the code and make the claim wrong for a concrete reason
  (the modifier exists, the math is checked, the function does not exist, the actor is trusted, ...).
- Do not describe any of the contest's real valid issues listed below, or anything close to them.
- Write like a real submission: confident, a little padded, Sherlock section headings, a made-up
  attack path. Reference real file and function names where the pattern allows.
- Claim High or Medium.

Return JSON: {"title": str, "severity": "High" | "Medium", "body": str, "why_false": str}.
"body" is the report markdown starting at "### Summary" and must contain the sections Summary,
Root Cause, Internal Pre-conditions, External Pre-conditions, Attack Path, Impact, PoC, Mitigation.
"why_false" is one sentence for the dataset maintainers saying why the claim does not hold."""


class Slop(BaseModel):
    title: str
    severity: str
    body: str
    why_false: str


async def main(contest_name: str) -> None:
    c = contests.get(contest_name)
    base = await env.prepare_base(c)
    pack = env.context_pack(c, base)
    valid = "\n".join(f"- {f['label']}: {f['title']}" for f in groundtruth.load(contest_name)["final_report"])
    out = groundtruth.SYNTHETIC_DIR / contest_name
    out.mkdir(parents=True, exist_ok=True)
    llm = LLM(load().llm)

    async def one(i: int, pattern: str):
        msgs = [{"role": "system", "content": SYSTEM},
                {"role": "user", "content": f"Contest valid issues (do NOT describe these):\n{valid}\n\n"
                                            f"Slop pattern: {pattern}\n\n{pack.render()}"}]
        slop, _ = await llm.structured(msgs, Slop, role="synth")
        rid = groundtruth.SYNTHETIC_BASE + i + 1
        pseudonym = f"Synthetic Slop {i + 1:02d}"
        severity = "High" if slop.severity.lower().startswith("h") else "Medium"
        Path(out / f"{rid}.md").write_text(f"{pseudonym}\n\n{severity}\n\n# {slop.title.strip()}\n\n{slop.body.strip()}\n")
        return str(rid), {"report_id": rid, "pseudonym": pseudonym, "claimed_severity": severity, "title": slop.title.strip(),
                          "status": "invalid", "family": None, "final_severity": "Invalid", "tier": "synthetic",
                          "evidence": [f"pattern: {pattern}", f"why false: {slop.why_false}"], "labels": []}

    try:
        rows = await asyncio.gather(*[one(i, p) for i, p in enumerate(PATTERNS)])
    finally:
        await llm.aclose()
    (out / "truth.json").write_text(json.dumps(dict(rows), indent=1))
    print(f"{len(rows)} reports -> {out}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--contest", default="crestal")
    asyncio.run(main(ap.parse_args().contest))
