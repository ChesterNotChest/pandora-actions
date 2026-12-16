"""Independent checks for module B journal, notification, push and mixed captures."""
from __future__ import annotations

import csv
import json
from collections import Counter, defaultdict
from pathlib import Path

LABELS = ("journal-create", "journal-update", "journal-readback")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def rows(path: Path):
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def role(uid: int) -> str:
    return "head" if (uid - 1) % 10 == 0 else "employee"


def check_baseline(baseline, manifest):
    accounts = manifest["accounts"]
    extended = "founder_id" in manifest
    founder_id = int(manifest.get("founder_id", 51))
    read_probe_id = int(manifest.get("read_probe_id", 52))
    user_count = int(manifest.get("user_count", len(accounts) - (2 if extended else 0)))
    require(user_count in (50, 200), f"baseline user_count {user_count}")
    departments = (user_count + 9) // 10
    history_total = sum((20, 100, 500)[i % 3] for i in range(user_count))
    expected = {"department": departments, "team": departments * 2,
                "app_user": user_count + (2 if extended else 0),
                "journal": user_count + (1 if extended else 0),
                "task": user_count * 60, "task_user": user_count * 60,
                "notification": history_total + (100 if extended else 0),
                "notification_user": history_total + (100 if extended else 0)}
    if extended:
        expected.update(customer=user_count, customer_user=user_count, liaison=0)
    for key, want in expected.items():
        require(baseline.get(key) == want, f"baseline {key}: {baseline.get(key)} != {want}")
    require(len(accounts) == expected["app_user"], "manifest accounts")
    for uid in range(1, user_count + 1):
        acc = accounts[str(uid)]
        require(acc["role"] == role(uid), f"role {uid}")
        if extended:
            require(len(acc.get("notification_ids", [])) == acc.get("history"), f"history {uid}")
            require(len(acc.get("unread_ids", [])) == acc.get("unread"), f"unread {uid}")
    if extended:
        require(accounts[str(founder_id)]["role"] == "founder", "founder role")
        require(accounts[str(read_probe_id)]["role"] == "read-probe", "read-probe role")
        require(len(accounts[str(read_probe_id)]["unread_ids"]) == 100, "read probe unread ids")
        require(baseline.get("founder_id") == founder_id, "baseline founder id")
        require(baseline.get("read_probe_id") == read_probe_id, "baseline read probe id")


def check_journal(directory: Path):
    baseline = json.loads((directory / "baseline.json").read_text(encoding="utf-8"))
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    check_baseline(baseline, manifest)
    vu = int(directory.name)
    uids = set(range(1, vu + 1))
    windows = {row["window"]: row for row in rows(directory / "windows.csv")}
    samples = rows(directory / "samples.csv")
    for row in samples:
        require(row["error"] == "", f"{row['window']} {row['label']} error={row['error']}")
        require(row["role"] == role(int(row["uid"])), f"sample role {row}")
    by_label = defaultdict(list)
    for row in samples:
        by_label[row["label"]].append(row)
    for label in LABELS:
        require(label in by_label, f"missing label {label}")
    create = [r for r in by_label["journal-create"] if r["window"] == "journal-create"]
    update = [r for r in by_label["journal-update"] if r["window"] == "journal-update"]
    readback = [r for r in by_label["journal-readback"] if r["window"] == "journal-readback"]
    require(len(create) == vu and len(update) == vu and len(readback) == vu, "journal sample counts")
    for label, group in (("create", create), ("update", update), ("readback", readback)):
        require({int(r["uid"]) for r in group} == uids, f"journal-{label} users")
        require(all(r["code"] == "200" for r in group), f"journal-{label} status")
    spread = max(int(r["utc_ms"]) for r in create) - min(int(r["utc_ms"]) for r in create)
    require(spread < 5000, f"journal-create batch started over 5s ({spread}ms)")
    for name in ("journal-create", "journal-update", "journal-readback"):
        require(name in windows, f"missing window {name}")
    return windows, samples


def check_preflight(directory: Path, manifest, vu: int):
    samples = rows(directory / "samples.csv")
    pre = [r for r in samples if r["label"] == "notification-push-preflight"]
    require(len(pre) >= 1, "missing notification-push-preflight sample")
    require(all(r["error"] == "" and r["code"] == "200" for r in pre), "preflight sample failed")
    info = json.loads((directory / "preflight" / "preflight.json").read_text(encoding="utf-8"))
    require(info.get("ok") is True and info.get("schedulerUsesRecorder") is True, "preflight json")
    require(info.get("emasEnabled") is False and info.get("emasAdapterPresent") is False,
            "preflight emas isolation")
    require(int(info.get("recipientUserId", 0)) == int(manifest["founder_id"]), "preflight recipient")
    db = json.loads((directory / "preflight" / "db.json").read_text(encoding="utf-8"))
    require(int(db["notification_id"]) == int(info["notificationId"]), "preflight db notification")
    require(str(db["recipients"]) == str(manifest["founder_id"]), "preflight db recipients")
    sink = directory / "preflight" / "sink.jsonl"
    if sink.exists():
        lines = [json.loads(l) for l in sink.read_text(encoding="utf-8").splitlines() if l.strip()]
        results = [l for l in lines if l.get("kind") == "result"]
        require(any(r.get("notificationId") == info["notificationId"]
                    and r.get("recipientUserId") == manifest["founder_id"]
                    and r.get("outcome") == "success" for r in results),
                "preflight push not received by recorder")


def check_push_calibration(directory: Path, manifest):
    cal_dir = directory / "push-calibration"
    if not cal_dir.exists():
        return
    samples = rows(directory / "samples.csv")
    cal = [r for r in samples if r["label"] == "notifications-push-calibration"]
    require(len(cal) >= 1, "missing push calibration sample")
    require(all(r["error"] == "" and r["code"] == "200" for r in cal), "push calibration sample failed")
    info = json.loads((cal_dir / "push-calibration.json").read_text(encoding="utf-8"))
    require(info.get("ok") is True, "push calibration json")
    slow = info["slow"]
    require(slow["blocked"] >= 1 and slow["committed"] is True, "slow latch not verified")
    require(slow["businessElapsedMs"] < 3000, "business waited for slow push")
    ff = info["firstFailure"]
    attempts = ff["attempts"]
    require(len(attempts) == 2 and attempts[0] == {"attempt": 1, "outcome": "fail"}
            and attempts[1] == {"attempt": 2, "outcome": "success"},
            f"first failure attempts {attempts}")
    sink = cal_dir / "sink.jsonl"
    lines = [json.loads(l) for l in sink.read_text(encoding="utf-8").splitlines() if l.strip()]
    slow_id = slow["notificationId"]
    require(any(l.get("kind") == "entry" and l.get("notificationId") == slow_id
                and l.get("committed") is True for l in lines), "slow entry commit evidence")
    require(any(l.get("kind") == "result" and l.get("notificationId") == slow_id
                and l.get("outcome") == "success" for l in lines), "slow result evidence")
    ff_id = ff["notificationId"]
    results = [l for l in lines if l.get("kind") == "result" and l.get("notificationId") == ff_id
               and l.get("recipientUserId") == manifest["founder_id"]]
    require(len(results) == 2, f"first failure result count {len(results)}")
    require(results[0]["attempt"] == 1 and results[0]["outcome"] == "fail", "ff attempt 1")
    require(results[1]["attempt"] == 2 and results[1]["outcome"] == "success", "ff attempt 2")
    require(results[0]["token"] == results[1]["token"], "ff idempotent token")


def check_scenario(directory: Path, scenario: str):
    baseline = json.loads((directory / "baseline.json").read_text(encoding="utf-8"))
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    check_baseline(baseline, manifest)
    require("founder_id" in manifest and "read_probe_id" in manifest,
            "notification scenario requires extended baseline")
    founder_id = int(manifest["founder_id"])
    read_probe_id = int(manifest["read_probe_id"])
    vu = int(directory.name)
    uids = set(range(1, vu + 1))
    windows = {row["window"]: row for row in rows(directory / "windows.csv")}
    for name in ("preflight", "warmup", "measure"):
        require(name in windows, f"missing window {name}")
    samples = rows(directory / "samples.csv")
    for row in samples:
        require(row["error"] == "", f"{row['window']} {row['label']} error={row['error']}")
    check_preflight(directory, manifest, vu)
    if scenario == "notification":
        check_push_calibration(directory, manifest)
    measure = [r for r in samples if r["window"] == "measure"]
    by_label = defaultdict(list)
    for row in measure:
        by_label[row["label"]].append(row)
    duration = 180 if vu == 2 else 600
    min_factor = {"notifications-trigger": 60, "notifications-list": 90,
                  "notification-unread-count": 120, "notifications-detail": 120}
    for label, factor in min_factor.items():
        group = by_label.get(label, [])
        require(group, f"missing label {label}")
        for row in group:
            if int(row["uid"]) in uids:
                require(row["role"] == role(int(row["uid"])), f"role {row}")
            require(row["code"] == "200", f"{label} status")
        vu_rows = [r for r in group if int(r["uid"]) in uids]
        require({int(r["uid"]) for r in vu_rows} == uids, f"{label} VU coverage")
        minimum = max(1, duration // 60 - 2) if label == "notifications-trigger" else max(1, duration // factor)
        per_uid = Counter(int(r["uid"]) for r in vu_rows)
        require(all(c >= minimum for c in per_uid.values()),
                f"{label} per-user samples {min(per_uid.values())} < {minimum}")
    if scenario == "notification":
        read_probe = [r for r in by_label.get("notification-read", []) if int(r["uid"]) == read_probe_id]
        require(read_probe, "missing notification-read probe samples")
        require(all(r["code"] == "200" and r["role"] == "read-probe" for r in read_probe),
                "notification-read probe status")
        require(len(read_probe) >= max(1, duration // 120), "notification-read probe count")
        founder_list = [r for r in by_label.get("notifications-list", []) if int(r["uid"]) == founder_id]
        founder_unread = [r for r in by_label.get("notification-unread-count", []) if int(r["uid"]) == founder_id]
        require(founder_list and founder_unread, "missing founder observer samples")
        require(all(r["code"] == "200" and r["role"] == "founder" for r in founder_list + founder_unread),
                "founder observer status")
    else:
        full = [r for r in by_label.get("task-calendar-full", []) if int(r["uid"]) in uids]
        stable = [r for r in by_label.get("task-calendar-stable", []) if int(r["uid"]) in uids]
        require({int(r["uid"]) for r in full} == uids, "task-calendar-full VU coverage")
        require(all(r["code"] == "200" and r["etag"] for r in full), "task-calendar-full status")
        require({int(r["uid"]) for r in stable} == uids, "task-calendar-stable VU coverage")
        require(all(r["code"] == "304" and r["etag"] for r in stable), "task-calendar-stable status")
        require(all(Counter(int(r["uid"]) for r in stable)[uid] >= max(1, duration // 20)
                    for uid in uids), "task-calendar-stable cadence")
        journal = [r for r in by_label.get("journal-create", []) if int(r["uid"]) in uids]
        require({int(r["uid"]) for r in journal} == uids, "mixed journal VU coverage")
        require(all(r["code"] == "200" for r in journal), "mixed journal status")
        require(len(journal) == vu, "mixed journal should write once per VU")
    # Reconciliation against DB and recording push substitute.
    rec = json.loads((directory / "reconciliation.json").read_text(encoding="utf-8"))
    triggers = int(rec["triggers"])
    require(triggers > 0, "no triggers recorded")
    require(int(rec["liaison_delta"]) == triggers, "liaison delta mismatch")
    require(int(rec["notification_delta"]) == triggers, "notification delta mismatch")
    require(int(rec["liaisons_verified"]) == triggers, "liaison verify count")
    require(int(rec["recipient_sets_ok"]) == triggers, "recipient set mismatch")
    require(int(rec["author_excluded_ok"]) == triggers, "author exclusion mismatch")
    require(int(rec["stub_success_ok"]) == triggers, "stub success count mismatch")
    require(int(rec["stub_success_keys"]) == int(rec["notification_delta"]), "stub unique keys")
    require(not rec["missing"], f"missing evidence: {rec['missing'][:3]}")
    require(not rec["unexpected_recipients"], "unexpected recipients")
    require(int(rec["dropped_log_count"]) == 0, "push drops logged")
    require(int(rec["permanently_failed_count"]) == 0, "push permanent failures logged")
    require(float(rec["drain_seconds"]) <= 60, "drain timeout")
    require((directory / "triggers.csv").exists(), "missing triggers.csv")
    require((directory / "push-observation.csv").exists(), "missing push-observation.csv")
    return windows, samples


def check_samples(directory: Path):
    baseline = json.loads((directory / "baseline.json").read_text(encoding="utf-8"))
    manifest = json.loads((directory / "manifest.json").read_text(encoding="utf-8"))
    if "founder_id" in manifest:
        scenario = directory.parent.name
        require(scenario in ("notification", "mixed"), f"unknown scenario {scenario}")
        return check_scenario(directory, scenario)
    return check_journal(directory)


if __name__ == "__main__":
    import sys
    directory = Path(sys.argv[1])
    check_samples(directory)
    print(directory.parent.name, directory.name, "OK")
