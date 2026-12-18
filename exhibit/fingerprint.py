"""Trace fingerprints and duplicate clustering.

Fingerprint of a confirmed exploit =
  fix location      in-scope functions whose code the minimal fix changed and that the attacker
                    called (strongest signal; see fix_on_path)
  attacker path     ordered state-changing calls from the test into in-scope contracts
  impacted storage  root state variables written in in-scope contracts (mapping keys removed)

Similarity is a weighted Jaccard over the three components. Clustering is online, in inbox order:
a new fingerprint joins the most similar earlier canonical if similarity >= threshold, otherwise it
becomes a canonical itself. That is exactly the DUPLICATE_BY_TRACE decision.

The text baseline does the same with TF-IDF cosine over title + summary + root cause.
"""

from __future__ import annotations

import math
import re
from collections import Counter
from dataclasses import asdict, dataclass, field


_RAW_SLOT = re.compile(r"0x[0-9a-f]{64}")


def _subwords(name: str) -> list[str]:
    parts = re.findall(r"[A-Z]?[a-z]+|[A-Z]+(?![a-z])|\d+", name or "")
    return [p.lower() for p in parts if p]


@dataclass
class Fingerprint:
    report_id: str
    fix_locations: list[str]
    calls: list[str]
    storage: list[str]

    def features(self) -> dict[str, set[str]]:
        # calls: distinct in-scope functions called, plus ordered transitions between distinct ones
        calls = [c.split(".", 1)[-1] for c in self.calls]  # drop the variable name, keep the function
        uniq = [c for i, c in enumerate(calls) if i == 0 or calls[i - 1] != c]
        grams = set(calls) | {f"{a}>{b}" for a, b in zip(uniq, uniq[1:])}
        # fix location: tokenized "File:function" so createAgent and createAgentWithNFT share
        # {file, create, agent} and a fix that guards a sibling function still scores partial credit
        fix: set[str] = set()
        for loc in self.fix_locations:
            file_, _, fn = loc.partition(":")
            fix.add(file_.lower())
            fix.update(p for p in _subwords(fn) if p not in {"with", "and", "the"})
        # storage: root variables; raw 32-byte slots (dynamic-array elements) cannot be named and are dropped
        storage = {v for v in self.storage if not _RAW_SLOT.fullmatch(v.split(".", 1)[-1])}
        return {"fix": fix, "calls": grams, "storage": storage}

    def to_json(self) -> dict:
        return asdict(self)


def fix_on_path(fix_locations: list[str], calls: list[str]) -> list[str]:
    """The changed functions the attacker actually called.

    A "minimal" fix is LLM-written and sometimes refactors neighbours too (for #260 it touched four
    functions to move payWithERC20's body into an internal helper). Only the changed functions on the
    attacker's call path say where the bug is. When the fix changed none of them (the bug sits in an
    internal function the trace does not show), every changed function is kept."""
    called = {c.split(".")[-1] for c in calls}
    on_path = [loc for loc in fix_locations if loc.partition(":")[2] in called]
    return on_path or list(fix_locations)


def jaccard(a: set, b: set) -> float | None:
    if not a and not b:
        return None
    return len(a & b) / len(a | b)


def similarity(x: Fingerprint, y: Fingerprint, w_fix: float = 0.5, w_calls: float = 0.3, w_storage: float = 0.2) -> float:
    fx, fy = x.features(), y.features()
    num = den = 0.0
    for key, w in (("fix", w_fix), ("calls", w_calls), ("storage", w_storage)):
        j = jaccard(fx[key], fy[key])
        if j is None:
            continue
        num += w * j
        den += w
    return num / den if den else 0.0


@dataclass
class Assignment:
    item: str
    canonical: str  # itself if it founded a cluster
    similarity: float  # to the canonical (1.0 for founders)
    runner_up: tuple[str, float] | None = None


@dataclass
class OnlineClusterer:
    threshold: float
    sim_fn: callable
    canon: list = field(default_factory=list)  # objects that founded clusters
    key_fn: callable = lambda o: o.report_id
    assignments: list[Assignment] = field(default_factory=list)

    def add(self, obj) -> Assignment:
        scored = sorted(((self.sim_fn(obj, c), self.key_fn(c)) for c in self.canon), reverse=True)
        k = self.key_fn(obj)
        if scored and scored[0][0] >= self.threshold:
            a = Assignment(k, scored[0][1], round(scored[0][0], 4), (scored[1][1], round(scored[1][0], 4)) if len(scored) > 1 else None)
        else:
            self.canon.append(obj)
            a = Assignment(k, k, 1.0, (scored[0][1], round(scored[0][0], 4)) if scored else None)
        self.assignments.append(a)
        return a

    def clusters(self) -> dict[str, list[str]]:
        out: dict[str, list[str]] = {}
        for a in self.assignments:
            out.setdefault(a.canonical, []).append(a.item)
        return out


TOKEN_RX = re.compile(r"[a-z][a-z0-9_]{2,}")
STOP = set("""the and for that this with from are was were will can could would should which when then than into onto
their there these those have has had not but any all its it's also such may might must been being user users
function contract contracts attacker issue vulnerability allows allow lead leads leading due because""".split())


def report_text_for_baseline(raw: str) -> str:
    """Title + summary + root cause (what a human triager skims)."""
    lines = raw.splitlines()
    title = next((l for l in lines if l.startswith("#")), "")
    keep = [title]
    for sec in re.split(r"^#{2,3} ", raw, flags=re.M)[1:]:
        if re.match(r"(summary|root cause|vulnerability detail)", sec.strip().lower()):
            keep.append(sec[:2000])
    return " ".join(keep)


def split_camel(tok: str) -> list[str]:
    parts = re.findall(r"[a-z]+|[A-Z][a-z]*|\d+", tok)
    return [p.lower() for p in parts if len(p) > 2]


class Tfidf:
    def __init__(self, docs: dict[str, str]):
        self.tf: dict[str, Counter] = {}
        for k, d in docs.items():
            toks = []
            for raw_tok in re.findall(r"[A-Za-z_][A-Za-z0-9_]+", d):
                low = raw_tok.lower()
                if TOKEN_RX.fullmatch(low) and low not in STOP:
                    toks.append(low)
                toks += [p for p in split_camel(raw_tok) if p not in STOP and p != low]
            self.tf[k] = Counter(toks)
        n = len(docs)
        df = Counter(t for c in self.tf.values() for t in c)
        self.idf = {t: math.log((1 + n) / (1 + d)) + 1 for t, d in df.items()}
        self.vec = {k: self._norm({t: (1 + math.log(c)) * self.idf[t] for t, c in tf.items()}) for k, tf in self.tf.items()}

    @staticmethod
    def _norm(v: dict[str, float]) -> dict[str, float]:
        n = math.sqrt(sum(x * x for x in v.values())) or 1.0
        return {t: x / n for t, x in v.items()}

    def cosine(self, a: str, b: str) -> float:
        va, vb = self.vec[a], self.vec[b]
        if len(va) > len(vb):
            va, vb = vb, va
        return sum(x * vb.get(t, 0.0) for t, x in va.items())


def cluster_text(order: list[str], docs: dict[str, str], threshold: float) -> OnlineClusterer:
    tf = Tfidf({k: docs[k] for k in order})
    oc = OnlineClusterer(threshold, lambda a, b: tf.cosine(a, b), key_fn=lambda x: x)
    for k in order:
        oc.add(k)
    return oc


def cluster_traces(fps: list[Fingerprint], threshold: float, weights: tuple[float, float, float] = (0.5, 0.3, 0.2)) -> OnlineClusterer:
    oc = OnlineClusterer(threshold, lambda a, b: similarity(a, b, *weights))
    for fp in fps:
        oc.add(fp)
    return oc
