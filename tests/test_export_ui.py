"""scripts/export_ui.py: ui/data/ must agree with the evidence bundles it is exported from."""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def test_export_matches_the_recorded_run(tmp_path):
    out = tmp_path / "crestal"
    subprocess.run([sys.executable, str(ROOT / "scripts/export_ui.py"), "--out", str(out)], check=True, cwd=ROOT)
    index = json.loads((out / "index.json").read_text())
    ev = json.loads((ROOT / "runs/eval.json").read_text())
    assert len(index["reports"]) == ev["n_reports"] == 31
    assert index["run"]["forge_runs"] == sum(r["verdict"]["attempts"] for r in index["reports"])
    counts = {}
    for r in index["reports"]:
        counts[r["verdict"]["verdict"]] = counts.get(r["verdict"]["verdict"], 0) + 1
        assert r["title"] and r["pseudonym"] and r["truth"]["status"]
        detail = json.loads((out / f"{r['rid']}.json").read_text())
        assert detail["submission"], r["rid"]
        times = [e["t"] for e in detail["log"]]
        assert times == sorted(times) and times[-1] <= r["verdict"]["wall_s"] + 0.01, r["rid"]
        assert len(detail["lanes"]) == r["verdict"]["lanes"], r["rid"]
    assert counts == ev["verdict_counts"]
    # 31 reports -> 6 trace groups + 6 unconfirmed
    groups = {r["verdict"]["duplicate_of"] or r["rid"] for r in index["reports"] if r["verdict"]["verdict"] != "UNCONFIRMED"}
    assert len(groups) + counts["UNCONFIRMED"] == 12
    # #108 was confirmed in round 2, so its winning lane's second attempt is the verified one
    d108 = json.loads((out / "108.json").read_text())
    winner = next(l for l in d108["lanes"] if l["id"] == "L04")
    assert [a["state"] for a in winner["attempts"]] == ["impact_measured", "impact_measured"]
    assert any(e["kind"] == "verified" for e in d108["log"])
    assert any(c.get("stream_marks") for c in d108["calls"] if c["role"] == "lane" and c["lane"] == "L04")
    rova = next(e for e in index["other_evals"] if e["id"] == "runs-rova")
    assert (rova["verified"]["hits"], rova["verified"]["of"]) == (8, 10)
