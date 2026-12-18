"""For each verified exploit in a run directory, the nearest valid issue by trace.

Compares fingerprints against the canonical-plus-duplicate fingerprints of the reference run
(default `runs/`), using the same weighted Jaccard the clusterer uses. Used to check whether
judged-invalid reports that produced an exploit exercise a known valid bug or something else.

    .venv/bin/python scripts/nearest_issue.py runs-invalid50
"""
import json
import sys
from pathlib import Path

from exhibit import fingerprint as fpm, groundtruth


def load(d: Path) -> dict[str, fpm.Fingerprint]:
    return {p.parent.name: fpm.Fingerprint(**json.loads(p.read_text())) for p in d.glob("*/fingerprint.json")}


def main(run_dir: str, ref_dir: str = "runs", contest: str = "crestal", threshold: float = 0.5) -> None:
    gt = groundtruth.load(contest)["reports"]
    ref = {rid: fp for rid, fp in load(Path(ref_dir)).items() if gt[rid]["status"] != "invalid"}
    for rid, fp in sorted(load(Path(run_dir)).items(), key=lambda kv: int(kv[0])):
        v = json.loads((Path(run_dir) / rid / "verdict.json").read_text())
        best = max(ref, key=lambda r: fpm.similarity(fp, ref[r]))
        sim = fpm.similarity(fp, ref[best])
        match = f"{gt[best]['family']} via #{best}" if sim >= threshold else "none"
        print(f"#{rid}\t{v['verdict']}\t{v['measured_severity']} ({v['severity_rule']})\tnearest {match} ({sim:.2f})\t{v['title'][:70]}")


if __name__ == "__main__":
    main(*sys.argv[1:])
