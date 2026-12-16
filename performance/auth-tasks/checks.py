"""Validate module A captures. Assertions live in performance/auth-tasks.jmx
and its Groovy flow; these checks replay the same evidence independently."""
from __future__ import annotations

import csv
import json
from collections import Counter, defaultdict
from pathlib import Path

LABELS = ("login-batch", "auth-me-probe", "task-default", "task-filter", "task-deep",
          "task-full", "task-stable-early", "task-invalidated-recompute", "task-index-miss",
          "task-calendar-full", "task-calendar-stable", "task-calendar-changed")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def rows(path: Path):
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def role(uid: int) -> str:
    return "head" if (uid - 1) % 10 == 0 else "employee"


def load(directory: Path):
    baseline = json.loads((directory / "baseline.json").read_text(encoding="utf-8"))
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    windows = {row["window"]: row for row in rows(directory / "windows.csv")}
    samples = rows(directory / "samples.csv")
    return baseline, manifest, windows, samples


def expected_counts(manifest):
    accounts = manifest["accounts"]
    user_count = int(manifest.get("user_count", len(accounts)))
    if manifest.get("counts"):
        counts = dict(manifest["counts"])
    else:
        departments = max(int(acc.get("department", 1)) for acc in accounts.values())
        notification = sum(20 if int(acc.get("bucket", 0)) == 0 else
                           100 if int(acc.get("bucket", 0)) == 1 else 500
                           for acc in accounts.values())
        counts = dict(department=departments, team=departments * 2,
                      app_user=user_count, auth_session=0, journal=user_count,
                      task=user_count * 60, task_user=user_count * 60,
                      notification=notification, notification_user=notification,
                      comment=None)
    return counts


def check_baseline(baseline, manifest):
    counts = expected_counts(manifest)
    for key in ("department", "team", "app_user", "auth_session", "journal",
                "task", "task_user", "notification", "notification_user"):
        expected = counts[key]
        require(baseline.get(key) == expected,
                f"baseline {key}: {baseline.get(key)} != {expected}")
    accounts = manifest["accounts"]
    require(len(accounts) == counts["app_user"], "manifest accounts")
    for uid in range(1, counts["app_user"] + 1):
        acc = accounts[str(uid)]
        require(acc["role"] == role(uid), f"role {uid}")
        require(len(acc["default_ids"]) == (600 if acc["role"] == "head" else 60), f"default total {uid}")
        require(len(acc["filter_ids"]) == 30, f"filter total {uid}")
        require(len(acc["deep_ids"]) == 20, f"deep size {uid}")
        require(len(acc["calendar_ids"]) == 24, f"calendar total {uid}")
        require(acc["calendar_task_id"] in acc["calendar_ids"], f"calendar task {uid}")
        require(acc["deep_page"] == (29 if acc["role"] == "head" else 2), f"deep page {uid}")


def check_samples(directory: Path):
    baseline, manifest, windows, samples = load(directory)
    check_baseline(baseline, manifest)
    vu = int(directory.name)
    uids = set(range(1, vu + 1))
    measured = [r for r in samples if r["window"] != "warmup"]
    by_label = defaultdict(list)
    for row in samples:
        by_label[row["label"]].append(row)
    for row in samples:
        require(row["error"] == "", f"{row['window']} {row['label']} error={row['error']}")
        require(row["role"] == role(int(row["uid"])), f"sample role {row}")
    for label in LABELS:
        require(label in by_label, f"missing label {label}")

    # login-batch / auth-me-probe: five batches, each VU once per batch, synchronized start.
    login = by_label["login-batch"]
    probe = by_label["auth-me-probe"]
    require(len(login) == vu * 5, f"login count {len(login)} != {vu * 5}")
    require(len(probe) == vu * 5, f"probe count {len(probe)} != {vu * 5}")
    batches = defaultdict(list)
    for row in login:
        batches[int(row["batch"])].append(row)
    require(sorted(batches) == [1, 2, 3, 4, 5], "login batches")
    for number, group in batches.items():
        require({int(r["uid"]) for r in group} == uids, f"login batch {number} accounts")
        require(all(r["code"] == "200" for r in group), f"login batch {number} status")
        finishes = [int(r["utc_ms"]) for r in group]
        require(max(finishes) - min(finishes) < 5000, f"login batch {number} finish spread too wide")
    jtl_path = directory / "requests.jtl"
    if jtl_path.exists():
        jtl_login = [r for r in rows(jtl_path) if r["label"] == "login-batch"]
        require(len(jtl_login) == vu * 5, "login JTL count")
        jtl_login.sort(key=lambda r: int(r["timeStamp"]))
        for number in range(5):
            chunk = jtl_login[number * vu:(number + 1) * vu]
            starts = [int(r["timeStamp"]) for r in chunk]
            require(max(starts) - min(starts) <= 1000, f"login batch {number + 1} start not synchronized")
    require(all(r["code"] == "200" for r in probe), "probe status")

    # Task labels are independently recorded per role and have enough samples.
    duration = 60 if vu < 10 else 600
    for label in ("task-default", "task-filter", "task-deep"):
        group = [r for r in measured if r["label"] == label and r["window"] == "task-load"]
        require(group, f"{label} missing measured samples")
        require({int(r["uid"]) for r in group} == uids, f"{label} users")
        require(all(r["code"] == "200" for r in group), f"{label} status")
        require(len(group) >= max(vu * duration // 10, vu), f"{label} sample count {len(group)}")
        if vu >= 10:
            require(any(r["role"] == "head" for r in group), f"{label} missing head role")
            require(any(r["role"] == "employee" for r in group), f"{label} missing employee role")
        # Every thread alternates all three labels in the same loop.
    for label in ("task-default", "task-filter", "task-deep"):
        counts = Counter(int(r["uid"]) for r in measured
                         if r["label"] == label and r["window"] == "task-load")
        require(set(counts) == uids and all(c > 0 for c in counts.values()), f"{label} per-user coverage")

    # Prime / stable / mutate conditional phases.
    prime = [r for r in samples if r["window"] == "prime" and r["label"] in
             ("task-full", "task-calendar-full")]
    for label, code in (("task-full", "200"), ("task-calendar-full", "200")):
        group = [r for r in prime if r["label"] == label]
        require(len(group) == vu, f"{label} count {len(group)}")
        require({int(r["uid"]) for r in group} == uids, f"{label} users")
        require(all(r["code"] == code and r["etag"] for r in group), f"{label} response")
    for label in ("task-stable-early", "task-calendar-stable"):
        group = [r for r in samples if r["window"] == "stable" and r["label"] == label]
        require(len(group) == vu, f"{label} count {len(group)}")
        require({int(r["uid"]) for r in group} == uids, f"{label} users")
        require(all(r["code"] == "304" and r["etag"] for r in group), f"{label} response")
    for label in ("task-calendar-changed", "task-invalidated-recompute"):
        group = [r for r in samples if r["window"] == "mutate" and r["label"] == label]
        require(len(group) == vu, f"{label} count {len(group)}")
        require({int(r["uid"]) for r in group} == uids, f"{label} users")
        require(all(r["code"] == "200" and r["etag"] for r in group), f"{label} response")

    # Index miss: prime, restart, replay (full SQL), control (early 304, no list SQL).
    index = [r for r in samples if r["label"] == "task-index-miss"]
    modes = {r["mode"]: r for r in index}
    require(set(modes) == {"prime", "replay", "control"}, f"index modes {set(modes)}")
    require(modes["prime"]["code"] == "200" and modes["prime"]["etag"], "index prime")
    require(modes["replay"]["code"] == "304" and modes["replay"]["etag"], "index replay")
    require(modes["control"]["code"] == "304" and modes["control"]["etag"], "index control")
    require(int(windows["index-replay"]["task_fetch"]) > 0, "index replay full list SQL missing")
    require(int(windows["index-control"]["task_fetch"]) == 0, "index control early 304 SQL not zero")

    # Window invariants.
    require(int(windows["stable"]["task_fetch"]) == 0, "stable window touched task table")
    require(int(windows["prime"]["task_fetch"]) > 0, "prime window did not read task table")
    require(int(windows["index-prime"]["task_fetch"]) > 0, "index prime did not read task table")
    for name in ("login", "warmup", "task-load", "prime", "stable", "mutate",
                 "index-prime", "index-replay", "index-control"):
        require(name in windows, f"missing window {name}")
    task_window = [r for r in samples if r["window"] == "task-load"]
    span = (max(int(r["utc_ms"]) for r in task_window) -
            min(int(r["utc_ms"]) for r in task_window)) / 1000
    require(duration - 20 <= span <= duration + 20, f"task-load span {span:.1f}s for {duration}s")
    if "warmup" in windows:
        warm = [r for r in samples if r["window"] == "warmup" and r["label"].startswith("task-")]
        require(warm, "missing warmup task requests")
    return windows, samples


def check_label(directory: Path, label: str):
    if label in ("login-batch", "auth-me-probe", "task-default", "task-filter", "task-deep",
                 "task-full", "task-stable-early", "task-invalidated-recompute",
                 "task-index-miss", "task-calendar-full", "task-calendar-stable",
                 "task-calendar-changed"):
        windows, samples = check_samples(directory)
        require(any(r["label"] == label and r["window"] != "warmup" or
                    (label in ("task-default", "task-filter", "task-deep") and r["label"] == label)
                    for r in samples), f"missing {label}")
        print(directory.parent.name, directory.name, label, "OK")
        return
    raise ValueError(f"unknown check {label}")


if __name__ == "__main__":
    import sys
    target = Path(sys.argv[1])
    name = sys.argv[2]
    check_label(target, name)
