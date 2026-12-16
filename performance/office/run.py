"""Isolated local driver for module B notifications, journals and mixed office load.

Uses a private test database, the local loadtest Spring profile with the
recording NotificationPushPort substitute, JMeter and local facility sampling.
Old journal evidence under performance/evidence/office is preserved; new runs
are stored under <run>/<scenario>/<vu>/.
"""
from __future__ import annotations

import csv
import datetime as dt
import importlib.util
import json
import os
import secrets
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import bcrypt
import pymysql

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
AUTH = ROOT / "performance" / "auth-tasks"
sys.path.insert(0, str(AUTH))
sys.path.insert(0, str(ROOT / "performance"))

spec = importlib.util.spec_from_file_location("auth_run", AUTH / "run.py")
auth_run = importlib.util.module_from_spec(spec)
spec.loader.exec_module(auth_run)
spec_f = importlib.util.spec_from_file_location("office_fixture", HERE / "fixture.py")
office_fixture = importlib.util.module_from_spec(spec_f)
spec_f.loader.exec_module(office_fixture)
require = auth_run.require
facility = auth_run.facility

BENCH = ROOT / "performance" / ".runtime" / "office"
EVIDENCE = ROOT / "performance" / "evidence" / "office"
JMX = ROOT / "performance" / "office.jmx"
FLOW = HERE / "flow.groovy"


def control(path, method="GET", body=None):
    url = auth_run.APP_URL + path
    data = json.dumps(body).encode("utf-8") if body is not None else None
    request = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json"},
                                     method=method)
    with urllib.request.urlopen(request, timeout=15) as response:
        return json.loads(response.read().decode("utf-8"))


def phase(tier: Path, db_name: str, name: str, window: str, props: dict, password: str):
    merged = dict(props)
    merged["pushSink"] = str((tier / "push-sink.jsonl").resolve())
    merged.setdefault("persist_state", "false")
    auth_run.jmeter_phase(tier, db_name, name, window, merged, password,
                          jmx_path=JMX, flow_path=FLOW)


def db_query(db_name, sql, params=()):
    with pymysql.connect(host=auth_run.DB_HOST, port=auth_run.DB_PORT,
                         user=auth_run.DB_USER, password=auth_run.DB_PASSWORD,
                         database=db_name, charset="utf8mb4") as conn:
        with conn.cursor(pymysql.cursors.DictCursor) as q:
            q.execute(sql, params)
            return q.fetchall()


def db_scalar(db_name, sql, params=()):
    rows = db_query(db_name, sql, params)
    if not rows:
        return 0
    return int(list(rows[0].values())[0])


class TierInstance:
    def __init__(self, run_id: str, scenario: str, vu: int):
        self.run_id = run_id
        self.scenario = scenario
        self.vu = vu
        self.dir = BENCH / run_id / scenario / str(vu)
        if self.dir.exists():
            shutil.rmtree(self.dir)
        self.dir.mkdir(parents=True)
        self.db = f"off_{run_id}_{scenario[:5]}_{vu}"
        self.proc = None
        self.log = None
        self.password = secrets.token_urlsafe(20)
        self.manifest = None
        self.founder_id = None
        self.read_probe_id = None

    def start(self):
        auth_run.prepare_database(self.db, self.dir)
        self.proc, self.log = auth_run.start_app(self.db, self.dir, "server.log")
        hashed = bcrypt.hashpw(self.password.encode(), bcrypt.gensalt(12, prefix=b"2a"))
        self.manifest = office_fixture.seed(auth_run.DB_HOST, auth_run.DB_PORT, auth_run.DB_USER,
                                            auth_run.DB_PASSWORD, self.db, hashed, self.dir)
        self.founder_id = int(self.manifest["founder_id"])
        self.read_probe_id = int(self.manifest["read_probe_id"])

    def stop(self):
        auth_run.stop_app(self.proc, self.log)
        self.proc = None
        self.log = None

    def restart(self):
        self.stop()
        self.proc, self.log = auth_run.start_app(self.db, self.dir, "server-restart.log")


def run_preflight(inst: TierInstance):
    control("/__loadtest/push/reset", "POST", {})
    phase(inst.dir, inst.db, "preflight", "preflight",
          {"push_preflight_threads": 1, "persist_state": "false"}, inst.password)
    info = json.loads((inst.dir / "preflight" / "preflight.json").read_text(encoding="utf-8"))
    require(info.get("ok") is True, "push preflight did not succeed")
    sink = inst.dir / "push-sink.jsonl"
    if sink.exists():
        shutil.copyfile(sink, inst.dir / "preflight" / "sink.jsonl")
    row = db_query(inst.db, """select l.id as liaison_id, l.status, l.author_user_id,
        n.id as notification_id, n.event_type,
        (select group_concat(nu.user_id order by nu.user_id) from notification_user nu
         where nu.notification_id=n.id) as recipients
        from liaison l join notification n on n.target_type='CUSTOMER_LIAISON'
        and n.target_id=l.id and n.event_type='CUSTOMER_LIAISON_REQUESTED'
        where l.id=%s""", (info["liaisonId"],))
    require(len(row) == 1, "preflight liaison/notification missing in database")
    row = row[0]
    require(row["notification_id"] == info["notificationId"], "preflight notification mismatch")
    require(row["recipients"] == str(inst.founder_id), "preflight recipient mismatch")
    (inst.dir / "preflight" / "db.json").write_text(
        json.dumps(row, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def run_push_calibration(inst: TierInstance):
    phase(inst.dir, inst.db, "push-calibration", "push-calibration",
          {"push_calibration_threads": 1, "persist_state": "false"}, inst.password)
    info = json.loads((inst.dir / "push-calibration" / "push-calibration.json").read_text(encoding="utf-8"))
    require(info.get("ok") is True, "push calibration did not succeed")
    sink = inst.dir / "push-sink.jsonl"
    if sink.exists():
        shutil.copyfile(sink, inst.dir / "push-calibration" / "sink.jsonl")
    ids = [info["slow"]["liaisonId"], info["firstFailure"]["liaisonId"]]
    rows = db_query(inst.db, """select l.id, l.status, l.author_user_id, n.id as notification_id,
        (select group_concat(nu.user_id order by nu.user_id) from notification_user nu
         where nu.notification_id=n.id) as recipients
        from liaison l join notification n on n.target_type='CUSTOMER_LIAISON' and n.target_id=l.id
        and n.event_type='CUSTOMER_LIAISON_REQUESTED' where l.id in (%s,%s)""", tuple(ids))
    require(len(rows) == 2, "calibration liaison rows missing")
    for row in rows:
        require(row["status"] == "PENDING", "calibration liaison not pending")
        require(row["recipients"] == str(inst.founder_id), "calibration recipient mismatch")
    (inst.dir / "push-calibration" / "db.json").write_text(
        json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def warmup(inst: TierInstance, seconds: int):
    props = {"measure_duration": seconds, "warmup_period_ms": 2000,
             "list_threads": inst.vu, "unread_threads": inst.vu, "detail_threads": inst.vu}
    if inst.scenario == "mixed":
        props["mixed_calendar_threads"] = inst.vu
    phase(inst.dir, inst.db, "warmup", "warmup", props, inst.password)


def measure(inst: TierInstance, seconds: int, offset_min=None, offset_max=None):
    control("/__loadtest/push/reset", "POST", {})
    base_liaison = db_scalar(inst.db, "select count(*) from liaison")
    base_notification = db_scalar(inst.db,
                                  "select count(*) from notification where target_type='CUSTOMER_LIAISON'")
    props = {"measure_duration": seconds, "persist_state": "false",
             "trigger_threads": inst.vu, "list_threads": inst.vu,
             "unread_threads": inst.vu, "detail_threads": inst.vu}
    if inst.scenario == "notification":
        props.update({"read_threads": 1, "founder_threads": 1})
    else:
        props.update({"mixed_calendar_threads": inst.vu, "mixed_journal_threads": inst.vu})
        if offset_min is not None:
            props["offsetMinMs"] = offset_min
            props["offsetMaxMs"] = offset_max
    phase(inst.dir, inst.db, "measure", "measure", props, inst.password)
    windows = list(csv.DictReader((inst.dir / "windows.csv").open(encoding="utf-8", newline="")))
    window_row = next(row for row in windows if row["window"] == "measure")
    measure_start = int(window_row["start_ms"])
    measure_end = int(window_row["end_ms"])
    drain_and_reconcile(inst, measure_start, measure_end, base_liaison, base_notification)


def parse_sink(path: Path):
    entries, results = [], []
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            try:
                obj = json.loads(line)
            except Exception:
                continue
            if obj.get("kind") == "entry":
                entries.append(obj)
            elif obj.get("kind") == "result":
                results.append(obj)
    return entries, results


def drain_and_reconcile(inst: TierInstance, measure_start, measure_end,
                        base_liaison, base_notification):
    founder = inst.founder_id
    expected = db_scalar(inst.db,
                         "select count(*) from notification where target_type='CUSTOMER_LIAISON'") - base_notification
    sink = inst.dir / "push-sink.jsonl"
    deadline = time.time() + 60
    start_drain = time.time()
    success_keys = set()
    while time.time() < deadline:
        _, results = parse_sink(sink)
        success_keys = {(r["notificationId"], r["recipientUserId"]) for r in results
                        if r.get("outcome") == "success"}
        if len(success_keys) >= expected:
            break
        time.sleep(0.5)
    drain_seconds = round(time.time() - start_drain, 3)
    server_log = (inst.dir / "server.log").read_text(encoding="utf-8", errors="replace")
    dropped = server_log.count("notification push dropped")
    permanently_failed = server_log.count("notification push failed permanently")
    # Merge trigger CSV rows for this measure window.
    trigger_files = [p for p in (inst.dir / "measure").glob("triggers-*.csv")]
    trigger_rows = []
    for path in sorted(trigger_files):
        with path.open(encoding="utf-8", newline="") as stream:
            for row in csv.DictReader(stream):
                trigger_rows.append(row)
    merged_triggers = inst.dir / "triggers.csv"
    with merged_triggers.open("w", encoding="utf-8", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=["utc_ms", "liaison_id", "customer_id", "author_uid"],
                                lineterminator="\n")
        writer.writeheader()
        writer.writerows(sorted(trigger_rows, key=lambda r: (int(r["utc_ms"]), int(r["liaison_id"]))))
    entries, results = parse_sink(sink)
    entry_by_key = {}
    for entry in entries:
        entry_by_key[(entry["notificationId"], entry["recipientUserId"])] = entry
    result_by_key = {}
    for result in results:
        result_by_key.setdefault((result["notificationId"], result["recipientUserId"]), []).append(result)

    liaison_ids = [int(r["liaison_id"]) for r in trigger_rows]
    db_rows = {}
    if liaison_ids:
        placeholders = ",".join(["%s"] * len(liaison_ids))
        rows = db_query(inst.db, f"""select l.id as liaison_id, l.author_user_id, l.status,
            n.id as notification_id, n.event_type, n.target_type, n.target_id,
            (select group_concat(nu.user_id order by nu.user_id) from notification_user nu
             where nu.notification_id=n.id) as recipients
            from liaison l left join notification n on n.target_type='CUSTOMER_LIAISON'
            and n.target_id=l.id and n.event_type='CUSTOMER_LIAISON_REQUESTED'
            where l.id in ({placeholders})""", tuple(liaison_ids))
        for row in rows:
            db_rows[int(row["liaison_id"])] = row
    obs_rows = []
    verified = 0
    recipient_ok = 0
    author_excluded = 0
    stub_ok = 0
    missing = []
    unexpected_recipient = []
    trigger_links = []
    for trigger in sorted(trigger_rows, key=lambda r: (int(r["utc_ms"]), int(r["liaison_id"]))):
        lid = int(trigger["liaison_id"])
        row = db_rows.get(lid)
        if not row or not row.get("notification_id"):
            missing.append(f"liaison:{lid}")
            continue
        verified += 1
        recipients = str(row.get("recipients") or "")
        expected_rec = str(founder)
        if recipients == expected_rec:
            recipient_ok += 1
        else:
            unexpected_recipient.append(dict(liaison_id=lid, recipients=recipients))
        if int(row["author_user_id"]) != founder and recipients != str(row["author_user_id"]):
            author_excluded += 1
        nid = int(row["notification_id"])
        calls = result_by_key.get((nid, founder), [])
        success = [c for c in calls if c.get("outcome") == "success"]
        if len(success) >= 1:
            stub_ok += 1
        else:
            missing.append(f"push:{nid}:{founder}")
        entry = entry_by_key.get((nid, founder))
        business_ms = int(trigger["utc_ms"])
        entry_ms = entry.get("atMs") if entry else None
        result_ms = success[0].get("startedMs") if success else None
        obs_rows.append(dict(
            liaison_id=lid, notification_id=nid, author_uid=row["author_user_id"],
            business_response_utc_ms=business_ms,
            stub_entry_utc_ms=entry_ms, stub_result_started_utc_ms=result_ms,
            entry_delta_ms=(entry_ms - business_ms) if entry_ms is not None else "",
            attempts=len(calls), outcome=",".join(c.get("outcome", "") for c in calls),
        ))
        trigger_links.append(dict(liaison_id=lid, notification_id=nid,
                                  author_uid=int(row["author_user_id"]),
                                  recipients=recipients, attempts=len(calls)))
    with (inst.dir / "push-observation.csv").open("w", encoding="utf-8", newline="") as out:
        fields = ["liaison_id", "notification_id", "author_uid", "business_response_utc_ms",
                  "stub_entry_utc_ms", "stub_result_started_utc_ms", "entry_delta_ms",
                  "attempts", "outcome"]
        writer = csv.DictWriter(out, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(obs_rows)
    liaison_delta = db_scalar(inst.db, "select count(*) from liaison") - base_liaison
    if inst.scenario == "notification":
        worker_groups = dict(trigger=inst.vu, list=inst.vu, unread=inst.vu,
                             detail=inst.vu, read=1, founder=1)
    else:
        worker_groups = dict(trigger=inst.vu, list=inst.vu, unread=inst.vu,
                             detail=inst.vu, mixed_calendar=inst.vu,
                             mixed_journal=inst.vu)
    reconciliation = dict(
        scenario=inst.scenario, vu=inst.vu, independent_accounts=inst.vu,
        worker_groups=worker_groups, worker_threads=sum(worker_groups.values()),
        measure_start_ms=measure_start,
        measure_end_ms=measure_end, triggers=len(trigger_rows),
        liaison_delta=liaison_delta, notification_delta=expected,
        liaisons_verified=verified, recipient_sets_ok=recipient_ok,
        author_excluded_ok=author_excluded, stub_success_ok=stub_ok,
        stub_success_keys=len(success_keys), missing=missing[:50],
        unexpected_recipients=unexpected_recipient[:50],
        drain_seconds=drain_seconds, unsettled_keys=len(missing),
        dropped_log_count=dropped, permanently_failed_count=permanently_failed,
        trigger_links=trigger_links[:2000],
    )
    (inst.dir / "reconciliation.json").write_text(
        json.dumps(reconciliation, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (inst.dir / "drain.json").write_text(
        json.dumps({k: reconciliation[k] for k in
                    ("drain_seconds", "unsettled_keys", "dropped_log_count",
                     "permanently_failed_count", "notification_delta", "triggers")},
                   ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def merge_samples(tier: Path):
    merged = tier / "samples.csv"
    files = sorted(tier.glob("*/samples-*.csv"))
    header = None
    with merged.open("w", encoding="utf-8", newline="") as out:
        for path in files:
            with path.open(encoding="utf-8", newline="") as stream:
                reader = csv.reader(stream)
                try:
                    head = next(reader)
                except StopIteration:
                    continue
                if header is None:
                    header = head
                    out.write(",".join(header) + "\n")
                require(head == header, f"CSV header mismatch in {path}")
                writer = csv.writer(out, lineterminator="\n")
                for row in reader:
                    writer.writerow(row)
    require(header is not None, "no samples captured")
    # Combined raw JMeter JTL for this tier.
    jtl_rows = []
    for path in sorted(tier.glob("*.jtl")):
        with path.open(encoding="utf-8", newline="") as stream:
            reader = csv.reader(stream)
            head = next(reader, None)
            if head is None:
                continue
            if not jtl_rows:
                jtl_rows.append(head)
            for row in reader:
                jtl_rows.append(row)
    if jtl_rows:
        with (tier / "requests.jtl").open("w", encoding="utf-8", newline="") as stream:
            csv.writer(stream, lineterminator="\n").writerows(jtl_rows)


def recovery(inst: TierInstance, seconds: int = 180):
    props = {"measure_duration": seconds, "persist_state": "false",
             "staggerRange": "60000:60000", "warmup_period_ms": "1000",
             "trigger_threads": 10, "list_threads": 10, "unread_threads": 10,
             "detail_threads": 10}
    if inst.scenario == "notification":
        props.update({"read_threads": 1, "founder_threads": 1})
    else:
        props.update({"mixed_calendar_threads": 10, "mixed_journal_threads": 10})
    phase(inst.dir, inst.db, "recovery", "recovery", props, inst.password)


def run_tier(run_id: str, scenario: str, vu: int, warmup_seconds: int, measure_seconds: int,
             calibration: bool):
    inst = TierInstance(run_id, scenario, vu)
    try:
        inst.start()
        run_preflight(inst)
        if calibration and scenario == "notification":
            run_push_calibration(inst)
        warmup(inst, warmup_seconds)
        if scenario == "mixed":
            if calibration:
                measure(inst, measure_seconds, 15000, 150000)
            else:
                measure(inst, measure_seconds, 30000, 480000)
        else:
            measure(inst, measure_seconds)
        if vu == 200:
            recovery(inst, 180)
    finally:
        inst.stop()
    merge_samples(inst.dir)
    version = subprocess.run(["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True,
                             text=True, check=True).stdout.strip()
    (BENCH / run_id / "version.txt").write_text(version + "\n", encoding="utf-8")


TIERS = (10, 30, 50, 100, 200)


def run(kind: str, selected=None):
    run_id = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dt%H%M%Sz")
    if kind == "calibrate":
        scenarios = [("notification", 2, 60, 180), ("mixed", 2, 60, 180)]
    elif kind == "measure":
        chosen = [int(v) for v in selected] if selected else list(TIERS)
        unknown = [v for v in chosen if v not in TIERS]
        if unknown:
            raise SystemExit(f"unknown formal tier(s): {unknown}; choose from {TIERS}")
        scenarios = [(scenario, vu, 60, 600) for scenario in ("notification", "mixed")
                     for vu in chosen]
    else:
        raise SystemExit("usage: run.py calibrate|measure [tier ...]|publish <cal> <measure>")
    for scenario, vu, warm, measured in scenarios:
        print(f"{run_id} {scenario} tier {vu}", flush=True)
        run_tier(run_id, scenario, vu, warm, measured, kind == "calibrate")
        print(f"{run_id} {scenario} tier {vu} done", flush=True)
    print(run_id)


def copy_file(source: Path, dest: Path, name: str):
    if (source / name).exists():
        shutil.copyfile(source / name, dest / name)


def publish(calibration: str, measurement: str):
    target = EVIDENCE
    target.mkdir(parents=True, exist_ok=True)
    keep = ("baseline.json", "manifest.json", "windows.csv", "samples.csv",
            "facility-samples.jsonl", "mysql-digests.csv", "triggers.csv",
            "push-sink.jsonl", "push-observation.csv", "reconciliation.json",
            "drain.json", "requests.jtl")
    for run_name in (calibration, measurement):
        source = BENCH / run_name
        require(source.is_dir(), f"missing run {run_name}")
        dest = target / run_name
        if dest.exists():
            shutil.rmtree(dest)
        dest.mkdir(parents=True)
        for path in sorted(source.rglob("*")):
            if not path.is_file():
                continue
            rel = path.relative_to(source)
            out = dest / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            if (path.name in keep or path.suffix == ".jtl"
                    or (path.name.endswith(".json") or path.name == "sink.jsonl")
                    and path.parent.name in ("preflight", "push-calibration")):
                shutil.copyfile(path, out)
        shutil.copyfile(source / "version.txt", dest / "version.txt")
    (target / "notification-runs.txt").write_text(calibration + "\n" + measurement + "\n",
                                                  encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("usage: run.py calibrate|measure [tier ...]|publish <cal> <measure>|tier <run> <scenario> <vu>")
    if sys.argv[1] == "publish":
        publish(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "tier":
        run_id, scenario, vu = sys.argv[2], sys.argv[3], int(sys.argv[4])
        measured = int(sys.argv[5]) if len(sys.argv) > 5 else 600
        run_tier(run_id, scenario, vu, 60, measured, False)
    elif sys.argv[1] == "measure":
        run("measure", sys.argv[2:])
    else:
        run(sys.argv[1])
