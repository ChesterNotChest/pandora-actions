"""Recompute merged formal/complete sample counts from archived raw zips.

Usage:
    python performance/archive/recompute_merge.py \
        --merge performance/archive/20261218t044833Z/merge.json

Every selected source is read from its run's ``raw.zip`` (never from ignored
working directories), its SHA-256 is verified against the merge record, and the
same selection rules as the original supplement merge are applied: the main
run's files are used unless a supplement source with ``replacement=true``
replaces the same root filename.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import math
import re
import zipfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = ROOT / "performance" / "archive"


def _zip_text(archive: Path, run_id: str, name: str) -> str:
    with zipfile.ZipFile(archive / run_id / "raw.zip") as bundle:
        try:
            data = bundle.read(name)
        except KeyError as exc:
            raise RuntimeError(f"{run_id}/raw.zip missing {name}") from exc
    return data.decode("utf-8-sig")


def _jtl_rows(text: str):
    reader = csv.DictReader(io.StringIO(text))
    return list(reader)


def _group_name(row):
    return re.sub(r" \d+-\d+$", "", row.get("threadName", ""))


def _percentile(values, pct):
    ordered = sorted(values)
    n = len(ordered)
    if not n:
        return 0.0
    pos = pct / 100.0 * (n + 1)
    lo = max(1, int(math.floor(pos)))
    hi = max(1, int(math.ceil(pos)))
    if lo >= n or hi > n:
        return ordered[-1]
    return ordered[lo - 1] + (pos - lo) * (ordered[hi - 1] - ordered[lo - 1])


def recompute(merge: dict, archive: Path = ARCHIVE):
    selected = {}
    for source in merge["sources"]:
        run = source["run"]
        name = source["file"]
        payload = _zip_text(archive, run, name)
        digest = hashlib.sha256(payload.encode("utf-8")).hexdigest()
        # raw.zip stores exact bytes; avoid newline translation by reading raw below.
        with zipfile.ZipFile(archive / run / "raw.zip") as bundle:
            raw = bundle.read(name)
        actual = hashlib.sha256(raw).hexdigest()
        if actual != source["sha256"]:
            raise RuntimeError(f"sha256 mismatch {run}/{name}: {actual} != {source['sha256']}")
        rows = _jtl_rows(payload)
        if len(rows) != int(source["samples"]):
            raise RuntimeError(
                f"sample count mismatch {run}/{name}: {len(rows)} != {source['samples']}")
        if source.get("replacement"):
            selected[name] = (run, rows)
        else:
            selected.setdefault(name, (run, rows))

    formal = []
    complete = []
    for name, (run, rows) in sorted(selected.items()):
        complete.extend(rows)
        if name.endswith("-formal.jtl"):
            formal.extend(rows)
    failures = [row for row in formal
                if str(row.get("success", "")).strip().lower() not in ("true", "1")]
    labels = Counter(f"{_group_name(row)}:{row.get('label', '')}" for row in failures)
    elapsed = [float(row.get("elapsed", 0) or 0) for row in formal]
    return {
        "selectedFiles": len(selected),
        "formalSamples": len(formal),
        "completeSamples": len(complete),
        "formalFailures": len(failures),
        "formalFailureLabels": dict(labels),
        "formalMeanMs": round(sum(elapsed) / len(elapsed), 2) if elapsed else 0.0,
        "formalP95Ms": round(_percentile(elapsed, 95), 2),
        "formalP99Ms": round(_percentile(elapsed, 99), 2),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--merge", default=str(ARCHIVE / "20261218t044833Z" / "merge.json"))
    parser.add_argument("--archive-root", default=str(ARCHIVE))
    args = parser.parse_args()
    merge = json.loads(Path(args.merge).read_text(encoding="utf-8"))
    result = recompute(merge, Path(args.archive_root))
    expected = {
        "formalSamples": int(merge["formalSamples"]),
        "completeSamples": int(merge["completeSamples"]),
        "formalFailures": int(merge["formalFailures"]),
    }
    for key in ("formalMeanMs", "formalP95Ms", "formalP99Ms"):
        if key in merge:
            expected[key] = round(float(merge[key]), 2)
            if abs(result[key] - expected[key]) > 0.01:
                raise SystemExit(f"merge mismatch: {result} expected {expected}")
    if any(result[key] != value for key, value in expected.items()
           if key not in ("formalMeanMs", "formalP95Ms", "formalP99Ms")):
        raise SystemExit(f"merge mismatch: {result} expected {expected}")
    print(json.dumps({"ok": True, **result}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
