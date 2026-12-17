"""Ground truth: GitHub labels + duplicate mapping + final-report cross-check.

What the real data looks like (see NOTES.md for the full investigation):
  * The judging repo's issues carry almost none of the labels a Sherlock judging repo used to carry
    (no High/Medium/Duplicate/Has Duplicates/Reward). Only the 7 canonical issues (Sponsor
    Confirmed / Will Fix), 4 reports labelled `Invalid`, and 28 judge-created Low/Info issues
    (#595-#622, no .md file) are labelled.
  * No issue has a `marked_as_duplicate` timeline event, and no comment names a canonical issue.
  * The final report (README.md / Audit_Report.pdf) gives each valid issue's source number and the
    "Found by" handle list, but handles are not the report pseudonyms, so they cannot be joined.

So membership of a valid family is derived in tiers, and every record says which tier it came from:
  gold      canonical source issue, GitHub label, timeline/comment duplicate link
  verified  hand-checked by reading the report (eval set; listed in VERIFIED below)
  silver    root-cause signature rule over title + summary + root cause (transparent regexes)
Silver family sizes are compared with the "Found by" counts and the differences are reported.
"""

from __future__ import annotations

import asyncio
import json
import re
import subprocess
from dataclasses import asdict, dataclass, field
from pathlib import Path

from . import contests
from .config import CACHE_DIR

# --------------------------------------------------------------------------------------------
# GitHub access (authenticated through the gh CLI)


def gh_api(path: str, paginate: bool = False) -> list | dict:
    # gh 2.45 has no --slurp; --jq '.[]' streams one JSON value per line across all pages.
    cmd = ["gh", "api", path] + (["--paginate", "--jq", ".[]"] if paginate else [])
    out = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout
    if paginate:
        return [json.loads(line) for line in out.splitlines() if line.strip()]
    return json.loads(out)


async def _gh_api_async(path: str, sem: asyncio.Semaphore) -> list:
    async with sem:
        proc = await asyncio.create_subprocess_exec(
            "gh", "api", "--paginate", "--jq", ".[]", path,
            stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE,
        )
        out, err = await proc.communicate()
        if proc.returncode != 0:
            raise RuntimeError(f"gh api {path} failed: {err.decode()[:300]}")
        return [json.loads(line) for line in out.decode().splitlines() if line.strip()]


def gt_dir(contest: contests.Contest) -> Path:
    d = CACHE_DIR / "contests" / contest.name / "gh"
    d.mkdir(parents=True, exist_ok=True)
    return d


def fetch_issues(contest: contests.Contest, refresh: bool = False) -> list[dict]:
    path = gt_dir(contest) / "issues.json"
    if path.exists() and not refresh:
        return json.loads(path.read_text())
    issues = gh_api(f"repos/{contest.judging_repo}/issues?state=all&per_page=100", paginate=True)
    slim = [
        {
            "number": i["number"],
            "title": i["title"],
            "state": i["state"],
            "labels": [l["name"] for l in i["labels"]],
            "comments": i["comments"],
        }
        for i in issues
        if "pull_request" not in i
    ]
    path.write_text(json.dumps(sorted(slim, key=lambda x: x["number"]), indent=1))
    return slim


def fetch_timelines(contest: contests.Contest, numbers: list[int], refresh: bool = False) -> dict[int, list]:
    path = gt_dir(contest) / "timelines.json"
    cached: dict[str, list] = json.loads(path.read_text()) if path.exists() and not refresh else {}
    missing = [n for n in numbers if str(n) not in cached]
    if missing:
        async def go():
            sem = asyncio.Semaphore(8)
            res = await asyncio.gather(
                *[_gh_api_async(f"repos/{contest.judging_repo}/issues/{n}/timeline?per_page=100", sem) for n in missing]
            )
            return dict(zip(missing, res))

        fetched = asyncio.run(go())
        for n, events in fetched.items():
            cached[str(n)] = [
                {
                    "event": e.get("event"),
                    "actor": (e.get("actor") or e.get("user") or {}).get("login"),
                    "label": (e.get("label") or {}).get("name"),
                    "body": e.get("body"),
                    "source_issue": ((e.get("source") or {}).get("issue") or {}).get("number"),
                    # GitHub's marked_as_duplicate events carry the canonical in `duplicate`/`canonical`
                    "canonical": ((e.get("canonical") or e.get("duplicate") or {}) or {}).get("number"),
                }
                for e in events
            ]
        path.write_text(json.dumps(cached))
    return {int(k): v for k, v in cached.items()}


# --------------------------------------------------------------------------------------------
# Final report parsing


@dataclass
class FinalIssue:
    label: str  # H-1, M-3 ...
    title: str
    source: int
    found_by: list[str]

    @property
    def severity(self) -> str:
        return "High" if self.label.startswith("H") else "Medium"


def parse_final_report(readme: Path) -> list[FinalIssue]:
    text = readme.read_text()
    out = []
    for block in re.split(r"^# Issue ", text, flags=re.M)[1:]:
        head, _, rest = block.partition("\n")
        label, _, title = head.partition(":")
        src = re.search(r"Source:\s*https://github\.com/[^\s]+/issues/(\d+)", rest)
        fb = re.search(r"## Found by\s*\n(.+?)\n", rest)
        names = [n.strip().replace("\\_", "_") for n in fb.group(1).split(",")] if fb else []
        out.append(FinalIssue(label.strip(), title.strip(), int(src.group(1)), [n for n in names if n]))
    return out


# --------------------------------------------------------------------------------------------
# Report files


@dataclass
class ReportMeta:
    report_id: int
    pseudonym: str
    claimed_severity: str
    title: str
    path: str


def report_files(contest: contests.Contest) -> dict[int, ReportMeta]:
    root = CACHE_DIR / "contests" / contest.name / "judging"
    out = {}
    for p in sorted(list(root.glob("[0-9]*.md")) + list((root / "invalid").glob("[0-9]*.md"))):
        # Real layout: pseudonym, blank, severity, blank, "# title", body.
        lines = p.read_text(errors="replace").splitlines()
        nonblank = [l.strip() for l in lines if l.strip()]
        title = next((l.lstrip("# ").strip() for l in nonblank[2:] if l.startswith("#")), "")
        out[int(p.stem)] = ReportMeta(int(p.stem), nonblank[0], nonblank[1], title, str(p))
    return out


def report_text(meta: ReportMeta) -> str:
    return Path(meta.path).read_text(errors="replace")


# --------------------------------------------------------------------------------------------
# Silver: root-cause signature rules (contest specific, deliberately readable)

FAMILY_RULES: dict[str, list[tuple[str, str]]] = {
    # family -> list of (where, regex). where = "title" | "core" (summary + root cause + title)
    "crestal": [
        ("M-6", "title", r"whitelist.*(bypass|createagentwithnft|without being|non.?whitelist|redundant)|createagentwithnft.*whitelist|(non.?whitelist|not whitelisted).*creat"),
        ("M-6", "core", r"createagentwithnft.{0,200}(whitelist|bypass)|(bypass|circumvent).{0,80}whitelist"),
        ("M-3", "title", r"updateworkerdeploymentconfig(withsig)?.*(replay|reuse|re-use)|(replay|reuse|re-use).*(updateworkerdeploymentconfig|deployment ?config|update.{0,20}config|over-pay)"),
        ("M-3", "core", r"updateworkerdeploymentconfigwithsig.{0,300}(replay|reuse|re-use|again)"),
        ("M-4", "title", r"setworkerpublickey.*(access control|impersonat|honest|other worker|lose funds)|(impersonat|honest workers?).*public key|public key.*(other|different) workers?"),
        ("M-5", "title", r"(worker|submitdeploymentrequest).*(dos|denial|stall|block|stuck|lock|cancel|timeout|never deploy|griefing|hijack|front.?run)|submitdeploymentrequest.*(access control|validation|unauthori[sz]ed|anyone)|(dos|denial|stuck|stall).*(deployment request|worker)|timeout mechanism|cancellation"),
        ("M-2", "title", r"signature.*(missing|incomplete|not .*(include|sign)).*param|missing param.*signature|privateworkeraddress.*sig|front-?running.*withsig|withsig.*front-?run|signature manipulation"),
        ("M-1", "title", r"index (to )?0|hardcode.*index|lost requests"),
        ("H-1", "title", r"pay ?with ?erc20|arbitrary .?from|approv(ed|al|es|e) .*(stol|steal|drain|theft)|(steal|drain|theft|stolen).*approv|unauthori[sz]ed (erc20 )?token transfer|unrestricted (erc20 )?(token )?transfer"),
        ("H-1", "core", r"paywitherc20.{0,400}(public|anyone|any user|access control|arbitrary|fromaddress)"),
    ]
}

# Families the lead judge filed as Low/Info (issues #595-#622). Reports matching these are not
# valid. Only the dominant one is encoded; anything outside the valid families is invalid anyway.
LOW_RULES: dict[str, list[tuple[str, str, str]]] = {
    "crestal": [("upgradeProject", "title", r"upgradeproject|upgrade (function|project)|reset (any|the|arbitrary|other)|project (state )?reset")],
}

# Hand-verified family membership (summary + root cause read; see NOTES.md "Eval set verification").
# Values are a valid family label, or "not-valid: <why>" for reports checked to be outside every
# valid family (including two the silver rules had misfiled).
VERIFIED: dict[str, dict[int, str]] = {
    "crestal": {
        277: "H-1", 406: "H-1", 442: "H-1", 526: "H-1",
        112: "M-3", 268: "M-3", 420: "M-3", 456: "M-3",
        108: "M-5", 149: "M-5", 213: "M-5", 446: "M-5",
        96: "M-6", 201: "M-6", 278: "M-6", 485: "M-6",
        64: "not-valid: getWorkerAddresses array growth via setWorkerPublicKey (silver rule misfiled it as M-5)",
        569: "not-valid: admin-only resetAgentCreationStatus (silver rule misfiled it as M-6)",
        185: "not-valid: block.timestamp salt for request ids",
        230: "not-valid: upgradeability safety / storage gaps",
        293: "not-valid: deploymentOwners unset for createProjectIDAndDeploymentRequest",
        434: "not-valid: NFT token id stays used after transfer",
        538: "not-valid: upgradeProject access control (judge Low/Info #620)",
        579: "not-valid: upgradeProject access control (judge Low/Info #620)",
    }
}

# Default eval set: 7 canonicals, 4 verified duplicates each of H-1, M-3, M-5, M-6, and 8 invalid
# reports (seeded sample from the non-valid pool, ambiguous ones replaced; 256 and 580 are gold
# invalid, and 580 describes the H-1 root cause, which makes it a deliberate false-confirmation probe).
EVAL_SETS: dict[str, dict[str, list[int]]] = {
    "crestal": {
        "default": sorted([260, 205, 225, 391, 467, 509, 576,
                           277, 406, 442, 526, 112, 268, 420, 456, 108, 149, 213, 446, 96, 201, 278, 485,
                           185, 230, 256, 293, 434, 538, 579, 580]),
        "smoke": [260, 391, 467, 576, 185],
        "canonical": [205, 225, 260, 391, 467, 509, 576],
    }
}


def _core_text(text: str) -> str:
    keep = []
    for sec in re.split(r"^#{2,3} ", text, flags=re.M):
        if re.match(r"(summary|root cause|vulnerability detail)", sec.strip().lower()):
            keep.append(sec[:2500])
    return " ".join(keep).lower()


def classify(contest: str, title: str, text: str) -> tuple[str | None, str]:
    t = title.lower()
    core = t + " " + _core_text(text)
    for low, where, rx in LOW_RULES.get(contest, []):
        if where == "title" and re.search(rx, t) and "paywitherc20" not in t:
            return f"LOW:{low}", f"title~/{rx}/"
    for fam, where, rx in FAMILY_RULES.get(contest, []):
        hay = t if where == "title" else core
        if re.search(rx, hay):
            return fam, f"{where}~/{rx[:60]}/"
    return None, ""


# --------------------------------------------------------------------------------------------
# Assembly


@dataclass
class Truth:
    report_id: int
    pseudonym: str
    claimed_severity: str
    title: str
    status: str  # canonical | duplicate | invalid | low
    family: str | None  # H-1 / M-3 ... for canonical+duplicate, else None
    final_severity: str  # High | Medium | Low/Info | Invalid
    tier: str  # gold | verified | silver
    evidence: list[str] = field(default_factory=list)
    labels: list[str] = field(default_factory=list)


def build(contest_name: str = "crestal", refresh: bool = False) -> dict:
    contest = contests.get(contest_name)
    root = CACHE_DIR / "contests" / contest.name
    issues = {i["number"]: i for i in fetch_issues(contest, refresh)}
    reports = report_files(contest)
    final = parse_final_report(root / "judging" / "README.md")
    by_source = {f.source: f for f in final}

    timelines = fetch_timelines(contest, sorted(reports), refresh)
    dup_links: dict[int, tuple[int, str]] = {}
    for n, events in timelines.items():
        for e in events:
            if e["event"] == "marked_as_duplicate" and e.get("canonical"):
                dup_links[n] = (e["canonical"], "timeline:marked_as_duplicate")
            elif e["event"] == "commented" and e.get("body"):
                m = re.search(r"duplicate of #(\d+)", e["body"], re.I)
                if m and n not in dup_links:
                    dup_links[n] = (int(m.group(1)), "comment:duplicate of")

    truths: dict[int, Truth] = {}
    verified = VERIFIED.get(contest.name, {})
    for rid, meta in reports.items():
        labels = issues.get(rid, {}).get("labels", [])
        text = report_text(meta)
        if rid in by_source:
            f = by_source[rid]
            t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "canonical", f.label, f.severity, "gold", [f"final report source of {f.label}"], labels)
        elif rid in dup_links and dup_links[rid][0] in by_source:
            f = by_source[dup_links[rid][0]]
            t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "duplicate", f.label, f.severity, "gold", [dup_links[rid][1]], labels)
        elif "Invalid" in labels or "/invalid/" in meta.path:
            t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "invalid", None, "Invalid", "gold", ["label Invalid" if "Invalid" in labels else "judging/invalid/ folder"], labels)
        elif rid in verified:
            fam = verified[rid]
            if fam.startswith(("H-", "M-")):
                sev = "High" if fam.startswith("H") else "Medium"
                t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "duplicate", fam, sev, "verified", ["hand-verified"], labels)
            else:
                t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "invalid", None, "Invalid", "verified", [f"hand-verified: {fam}"], labels)
        else:
            fam, why = classify(contest.name, meta.title, text)
            if fam and not fam.startswith("LOW:"):
                sev = "High" if fam.startswith("H") else "Medium"
                t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "duplicate", fam, sev, "silver", [why], labels)
            elif fam:
                t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "low", None, "Low/Info", "silver", [why], labels)
            else:
                t = Truth(rid, meta.pseudonym, meta.claimed_severity, meta.title, "invalid", None, "Invalid", "silver", ["no valid-family signature; not in final report"], labels)
        truths[rid] = t

    # Cross-check family sizes against "Found by"
    checks = []
    for f in final:
        members = [t for t in truths.values() if t.family == f.label]
        checks.append({
            "issue": f.label,
            "source": f.source,
            "found_by": len(f.found_by),
            "derived_members": len(members),
            "by_tier": {tier: sum(1 for m in members if m.tier == tier) for tier in ("gold", "verified", "silver")},
            "match": len(members) == len(f.found_by),
        })

    judge_low = sorted(
        ({"number": i["number"], "title": i["title"], "labels": i["labels"]} for i in issues.values() if i["number"] not in reports),
        key=lambda x: x["number"],
    )
    result = {
        "contest": contest.name,
        "final_report": [asdict(f) | {"severity": f.severity} for f in final],
        "found_by_check": checks,
        "duplicate_links_found_on_github": len(dup_links),
        "label_counts": _count(l for i in issues.values() for l in i["labels"]),
        "judge_created_issues": judge_low,
        "reports": {str(k): asdict(v) for k, v in sorted(truths.items())},
    }
    out = root / "groundtruth.json"
    out.write_text(json.dumps(result, indent=1))
    return result


def _count(it) -> dict:
    d: dict = {}
    for x in it:
        d[x] = d.get(x, 0) + 1
    return dict(sorted(d.items(), key=lambda kv: -kv[1]))


def load(contest_name: str = "crestal") -> dict:
    path = CACHE_DIR / "contests" / contest_name / "groundtruth.json"
    if not path.exists():
        return build(contest_name)
    return json.loads(path.read_text())


if __name__ == "__main__":
    r = build()
    print(json.dumps(r["found_by_check"], indent=1))
    print("github duplicate links:", r["duplicate_links_found_on_github"])
