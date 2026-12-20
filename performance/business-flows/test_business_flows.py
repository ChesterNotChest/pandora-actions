import copy
import csv
import importlib.util
import json
import math
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import checks
import validate


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


fixture = load_module("business_fixture_for_test", HERE / "fixture.py")


def build_fixture(threads=50, warmup=60, sample=600, day=None):
    day = day or validate.business_date_today()
    manifest = {
        "day": day,
        "user_count": 200,
        "counts": {"department": 20, "team": 40, "app_user": 200,
                   "journal": 200, "task": 12000, "task_user": 12000},
        "founder_id": 201,
        "read_probe_id": 202,
        "customers": {str(i): i for i in range(1, 201)},
        "accounts": {},
    }
    for uid in range(1, 201):
        manifest["accounts"][str(uid)] = {
            "role": "head" if uid % 10 == 1 else "employee",
            "bucket": (uid - 1) % 3,
            "department": (uid - 1) // 10 + 1,
            "default_ids": [uid * 10],
            "filter_ids": [uid * 10 + 1],
            "deep_ids": [uid * 10],
            "calendar_ids": [uid * 10 + 2],
            "calendar_task_id": uid * 10 + 2,
            "customer_id": uid,
        }
    manifest["accounts"]["201"] = {"role": "founder", "history": 0, "unread": 0}
    manifest["accounts"]["202"] = {"role": "read-probe", "history": 100, "unread": 100}
    capacity = fixture.capacity_for(threads, warmup, sample)
    accounts = [{"user_id": 203 + i, "username": f"perfjournal-20260101-{i:04d}",
                 "business_date": day} for i in range(capacity["total"])]
    cursor = 0
    windows = {}
    for win, seconds, per_thread in [
        ("warmup", warmup, capacity["keys_per_thread"]["warmup"]),
        ("sample", sample, capacity["keys_per_thread"]["sample"]),
    ]:
        keys = []
        for thread in range(threads):
            for iteration in range(per_thread):
                acc = accounts[cursor]
                cursor += 1
                keys.append({"window": win, "thread": thread, "iteration": iteration,
                             "key": f"{win}:{thread}:{iteration}",
                             "user_id": acc["user_id"],
                             "username": acc["username"], "business_date": day})
        windows[win] = {"seconds": seconds, "keys_per_thread": per_thread,
                        "required": threads * per_thread, "available": len(keys), "keys": keys}
    tiers = {}
    for tier in (10, 30, 50, 100, 200):
        need = fixture.capacity_for(tier, warmup, sample)
        tiers[str(tier)] = {"threads": tier,
                            "warmup_required": need["warmup"],
                            "sample_required": need["sample"],
                            "total_required": need["total"],
                            "satisfied": threads >= tier and capacity["total"] >= need["total"]}
    manifest["journal_pool"] = {
        "namespace": "perfjournal",
        "business_date": day,
        "threads": threads,
        "warmup_seconds": warmup,
        "sample_seconds": sample,
        "keys_per_thread": capacity["keys_per_thread"],
        "account_count": capacity["total"],
        "required": {"warmup": capacity["warmup"], "sample": capacity["sample"],
                     "total": capacity["total"]},
        "available": {"warmup": capacity["warmup"], "sample": capacity["sample"],
                      "total": capacity["total"]},
        "department": {"dept_id": 21, "name": f"perfjournal-dept-{day.replace('-', '')}"},
        "accounts": accounts,
        "windows": windows,
        "tiers": tiers,
        "original_business_account_ids": list(range(1, 203)),
        "added_user_ids": [a["user_id"] for a in accounts],
    }
    baseline = {
        "day": day, "department": 20, "team": 40, "app_user": 202,
        "journal": 201, "task": 12000, "task_user": 12000,
        "notification": 100, "notification_user": 100,
        "customer": 200, "customer_user": 200, "liaison": 0,
        "history": [20, 100, 500], "unread": [5, 20, 100],
        "founder_id": 201, "read_probe_id": 202, "unread_probe": 100,
        "mysql": "9.3.0",
    }
    baseline["original"] = copy.deepcopy(baseline)
    baseline["journal_pool"] = {
        "business_date": day,
        "namespace": "perfjournal",
        "department_id": 21,
        "department_name": manifest["journal_pool"]["department"]["name"],
        "app_user_appended": capacity["total"],
        "app_user_total": 202 + capacity["total"],
        "department_total": 21,
        "journal_on_business_date": 0,
        "original_journal_on_business_date": 0,
        "pool_users_with_existing_journal_on_business_date": 0,
        "duplicate_user_ids": 0,
        "overlap_with_business_accounts": 0,
        "account_ids_from_database_insert": True,
        "original_business_baseline_preserved": True,
        "appended_keys": {"warmup": capacity["warmup"], "sample": capacity["sample"],
                          "total": capacity["total"]},
        "tier_capacity": tiers,
        "checks": {
            "no_overlap_with_business_accounts": True,
            "no_duplicate_user_ids": True,
            "business_day_journal_empty": True,
            "pool_business_day_journal_empty": True,
            "original_counts_unchanged": True,
            "business_key_resolution_verified": True,
        },
    }
    return manifest, baseline


def env_for(day):
    return {
        "baseUrl": "http://127.0.0.1:18080",
        "dbHost": "127.0.0.1",
        "dbPort": "33306",
        "dbName": "runtime_test",
        "dbUser": "fixture",
        "profile": "dev,loadtest",
    }


class UnifiedRunCheckTests(unittest.TestCase):
    def make_run(self, tmp, tiers=(10, 30, 50, 100, 200), fail=None, empty=None):
        run = Path(tmp)
        for domain in ("auth", "office", "runtime", "mysql", "business"):
            for tier in tiers:
                name = f"{domain}-{tier}-formal.jtl"
                if name == fail:
                    body = "timeStamp,elapsed,label,success\n1,1,business-chain:x,false\n"
                elif name == empty:
                    body = "timeStamp,elapsed,label,success\n"
                else:
                    body = "timeStamp,elapsed,label,success\n1,1,sample,true\n"
                (run / name).write_text(body, encoding="utf-8")
        return run

    def test_unified_run_requires_all_tiers_and_samples(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp)
            result = checks.check_unified_run(run)
            self.assertTrue(result["ok"])
            self.assertEqual(result["formal_files"], 25)
            self.assertEqual(result["formal_samples"], 25)

    def test_unified_run_rejects_missing_zero_prepare_and_assertion_failures(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp)
            (run / "business-200-formal.jtl").unlink()
            with self.assertRaises(checks.ValidationError):
                checks.check_unified_run(run)
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp, empty="auth-200-formal.jtl")
            with self.assertRaises(checks.ValidationError):
                checks.check_unified_run(run)
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp, fail="business-100-formal.jtl")
            with self.assertRaises(checks.ValidationError):
                checks.check_unified_run(run)
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp)
            (run / "prepared-business-200.failed").write_text("failed", encoding="utf-8")
            with self.assertRaises(checks.ValidationError):
                checks.check_unified_run(run)
        with tempfile.TemporaryDirectory() as tmp:
            run = self.make_run(tmp, tiers=(10, 30, 50, 100))
            with self.assertRaises(checks.ValidationError):
                checks.check_unified_run(run)


class FixtureCapacityTests(unittest.TestCase):
    def test_default_tier_capacity(self):
        self.assertEqual(fixture.capacity_for(10)["total"], 110)
        self.assertEqual(fixture.capacity_for(30)["total"], 330)
        self.assertEqual(fixture.capacity_for(50)["total"], 550)
        self.assertEqual(fixture.capacity_for(100)["total"], 1100)
        self.assertEqual(fixture.capacity_for(200)["total"], 2200)
        self.assertEqual(fixture.keys_per_thread(60), 1)
        self.assertEqual(fixture.keys_per_thread(600), 10)
        self.assertEqual(fixture.keys_per_thread(61), 2)
        self.assertEqual(fixture.capacity_for(10, 120, 600),
                         {**fixture.capacity_for(10, 120, 600),
                          "warmup": 20, "sample": 100, "total": 120,
                          "keys_per_thread": {"warmup": 2, "sample": 10}})


class SharedFixtureTests(unittest.TestCase):
    def test_shared_fixture_passes_and_rejects_bad_inputs(self):
        manifest, baseline = build_fixture(threads=200)
        env = env_for(manifest["day"])
        props = {k: env[k] for k in ("baseUrl", "dbHost", "dbPort", "dbName", "profile")}
        result = checks.check_shared_fixture(
            manifest=manifest, baseline=baseline, env=env, jmeter_props=props)
        self.assertTrue(result["ok"])
        self.assertEqual(result["journal_accounts"], 2200)
        self.assertEqual(result["tiers"]["10"]["required"], 110)
        self.assertEqual(result["tiers"]["30"]["required"], 330)
        self.assertEqual(result["tiers"]["50"]["required"], 550)
        self.assertEqual(result["tiers"]["100"]["required"], 1100)
        self.assertEqual(result["tiers"]["200"]["required"], 2200)
        self.assertIn("spring_profile", result["negative_checks"])

        bad = copy.deepcopy(env)
        bad["dbPort"] = "3306"
        with self.assertRaises(validate.ValidationError):
            validate.validate_session(bad)

        bad_manifest = copy.deepcopy(manifest)
        bad_manifest["journal_pool"]["accounts"].pop()
        with self.assertRaises(validate.ValidationError):
            checks.check_shared_fixture(manifest=bad_manifest, baseline=baseline,
                                        env=env, verify_negative=False)

        bad_baseline = copy.deepcopy(baseline)
        bad_baseline["app_user"] = 203
        with self.assertRaises(validate.ValidationError):
            checks.check_shared_fixture(manifest=manifest, baseline=bad_baseline,
                                        env=env, verify_negative=False)

        bad_props = dict(props)
        bad_props["profile"] = "prod"
        with self.assertRaises(validate.ValidationError):
            checks.check_shared_fixture(manifest=manifest, baseline=baseline,
                                        env=env, jmeter_props=bad_props,
                                        verify_negative=False)

    def test_single_tier_pool_check(self):
        manifest, baseline = build_fixture(threads=10)
        env = env_for(manifest["day"])
        result = checks.check_shared_fixture(
            manifest=manifest, baseline=baseline, env=env, threads=10,
            verify_negative=True)
        self.assertTrue(result["ok"])
        self.assertEqual(result["journal_accounts"], 110)
        with self.assertRaises(validate.ValidationError):
            checks.check_shared_fixture(manifest=manifest, baseline=baseline,
                                        env=env, verify_negative=False)


class JournalKeyTests(unittest.TestCase):
    def build_rows(self, manifest, threads=2, sample_iters=2):
        pool = manifest["journal_pool"]
        rows = []
        base = 1_700_000_000_000
        journal_id = 9000
        for thread in range(threads):
            # warmup iteration 0
            for win, iterations, offset in (("warmup", 1, 0), ("sample", sample_iters, 60000)):
                for it in range(iterations):
                    entry = next(k for k in pool["windows"][win]["keys"]
                                 if k["thread"] == thread and k["iteration"] == it)
                    key = entry["key"]
                    uid = entry["user_id"]
                    journal_id += 1
                    start = base + offset + it * 60000
                    for order, (step, op, content) in enumerate([
                        ("journal-create", "create", f"create-{key}-{thread}"),
                        ("journal-update", "update", f"update-{key}-{thread}"),
                        ("journal-readback", "readback", f"update-{key}-{thread}"),
                    ]):
                        rows.append({
                            "scenario": "journal-write", "window": win, "sample_type": "step",
                            "step": step, "thread": thread, "iteration": it, "key": key,
                            "business_date": manifest["day"], "user_id": uid, "role": "journal",
                            "operation": op, "code": 200, "success": 1, "elapsed_ms": 12,
                            "started_ms": start + order, "ended_ms": start + order + 12,
                            "error": "", "record_id": journal_id, "content": content,
                        })
                    rows.append({
                        "scenario": "journal-write", "window": win, "sample_type": "chain",
                        "step": "chain", "thread": thread, "iteration": it, "key": key,
                        "business_date": manifest["day"], "user_id": uid, "role": "journal",
                        "operation": "chain", "code": 200, "success": 1, "elapsed_ms": 36,
                        "started_ms": start, "ended_ms": start + 36,
                        "error": "", "record_id": journal_id, "content": "",
                    })
        db_rows = []
        seen = {}
        for r in rows:
            if r["step"] == "journal-create":
                seen[r["user_id"]] = {"journal_id": r["record_id"], "user_id": r["user_id"],
                                      "business_date": r["business_date"],
                                      "content": f"update-{r['key']}-{r['thread']}"}
        db_rows = list(seen.values())
        return rows, db_rows

    def test_journal_keys_pass_and_detect_failures(self):
        manifest, baseline = build_fixture(threads=50)
        rows, db_rows = self.build_rows(manifest)
        result = checks.check_journal_keys(rows, manifest, baseline=baseline,
                                           threads=2, warmup_seconds=60,
                                           sample_seconds=600, db_rows=db_rows)
        self.assertTrue(result["ok"])
        self.assertEqual(result["create_count"], 6)
        self.assertEqual(result["db_created"], 6)

        duplicate = copy.deepcopy(rows)
        created = [r for r in duplicate if r["step"] == "journal-create"]
        created[1]["key"] = created[0]["key"]
        with self.assertRaises(validate.ValidationError):
            checks.check_journal_keys(duplicate, manifest, baseline=baseline,
                                      threads=2, warmup_seconds=60, sample_seconds=600)

        fast = copy.deepcopy(rows)
        sample_chain = [r for r in fast if r["sample_type"] == "chain"
                        and r["window"] == "sample" and r["thread"] == 0]
        sample_chain[1]["started_ms"] = sample_chain[0]["started_ms"] + 1000
        sample_chain[1]["iteration"] = 1
        # 同步该轮创建步骤启动时间
        for r in fast:
            if r["thread"] == 0 and r["window"] == "sample" and r["iteration"] == 1:
                r["started_ms"] = sample_chain[1]["started_ms"] + 10
        with self.assertRaises(validate.ValidationError):
            checks.check_journal_keys(fast, manifest, baseline=baseline,
                                      threads=2, warmup_seconds=60, sample_seconds=600)

        missing_db = db_rows[:-1]
        with self.assertRaises(validate.ValidationError):
            checks.check_journal_keys(rows, manifest, baseline=baseline,
                                      threads=2, warmup_seconds=60,
                                      sample_seconds=600, db_rows=missing_db)

        wrong_content = copy.deepcopy(rows)
        for r in wrong_content:
            if r["step"] == "journal-readback":
                r["content"] = "different"
        with self.assertRaises(validate.ValidationError):
            checks.check_journal_keys(wrong_content, manifest, baseline=baseline,
                                      threads=2, warmup_seconds=60, sample_seconds=600)


class CalendarCaptureTests(unittest.TestCase):
    def valid_capture(self):
        return {
            "recorded": True, "redacted": True, "status": "recorded",
            "source": "Android emulator Pixel_7 API 35",
            "device": "emulator-5554",
            "steps": [
                {"order": 1, "action": "open-default-month", "view": "month",
                 "request": {"method": "GET", "path": "/api/tasks", "params": {
                     "status": ["IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"],
                     "associatedOnly": "true", "rangeStart": "{{month_start}}",
                     "rangeEnd": "{{month_end}}", "page": "0", "size": "100"}}},
                {"order": 2, "action": "click-date-local-switch", "view": "week",
                 "local_only": True, "request": None},
                {"order": 3, "action": "enter-week", "view": "week",
                 "request": {"method": "GET", "path": "/api/tasks", "params": {
                     "status": ["IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"],
                     "associatedOnly": "true", "rangeStart": "{{week_start}}",
                     "rangeEnd": "{{week_end}}", "page": "0", "size": "100"}}},
                {"order": 4, "action": "enter-day", "view": "day",
                 "request": {"method": "GET", "path": "/api/tasks", "params": {
                     "status": ["IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"],
                     "associatedOnly": "true", "rangeStart": "{{day_start}}",
                     "rangeEnd": "{{day_end}}", "page": "0", "size": "100"}}},
                {"order": 5, "action": "open-task-detail", "view": "day",
                 "request": {"method": "GET", "path": "/api/tasks/{{task_id}}",
                             "params": {}}},
            ],
        }

    def test_valid_capture_and_checks(self):
        result = checks.check_calendar_capture(self.valid_capture())
        self.assertTrue(result["ok"])
        self.assertEqual(result["request_count"], 4)
        self.assertEqual(result["local_switch_count"], 1)
        self.assertEqual(result["views"], ["day", "month", "week"])
        recorded = checks.check_calendar_capture(
            capture=HERE / "calendar-capture.json",
            jmx=ROOT / "performance" / "business-flows.jmx",
            flow=HERE / "flow.groovy")
        self.assertTrue(recorded["ok"])
        self.assertGreaterEqual(recorded["request_count"], 4)
        self.assertEqual(recorded["views"], ["day", "month", "week"])
        local_capture = self.valid_capture()
        for step in local_capture["steps"][2:4]:
            step.update(local_only=True, request=None)
        local_result = checks.check_calendar_capture(local_capture)
        self.assertEqual(local_result["request_count"], 2)
        self.assertEqual(local_result["views"], ["day", "month", "week"])
        bad = self.valid_capture()
        bad["steps"][1]["request"] = {"method": "GET", "path": "/api/tasks", "params": {}}
        with self.assertRaises(validate.ValidationError):
            checks.check_calendar_capture(bad)
        bad = self.valid_capture()
        bad["steps"][4]["request"]["method"] = "POST"
        with self.assertRaises(validate.ValidationError):
            checks.check_calendar_capture(bad)
        bad = self.valid_capture()
        bad["steps"][0]["request"]["params"]["associatedOnly"] = "false"
        with self.assertRaises(validate.ValidationError):
            checks.check_calendar_capture(bad)
        bad = self.valid_capture()
        bad["steps"][0]["headers"] = {"Authorization": "Bearer secret"}
        with self.assertRaises(validate.ValidationError):
            checks.check_calendar_capture(bad)
        bad = self.valid_capture()
        bad["recorded"] = False
        bad["status"] = "blocked"
        with self.assertRaises(validate.ValidationError):
            checks.check_calendar_capture(bad)


class MixedNativePlanTests(unittest.TestCase):
    def build_mixed_evidence(self, tmp, threads=10):
        tmp = Path(tmp)
        manifest, baseline = build_fixture(threads=threads)
        run_start = 10_000_000
        warmup_end = run_start + 60_000
        formal_end = warmup_end + 600_000
        window = {
            "tier": threads, "threads": threads, "warmup_seconds": 60,
            "sample_seconds": 600, "run_start": run_start,
            "warmup_end": warmup_end, "formal_end": formal_end,
            "ready": [{"tier": threads, "thread": i,
                       "ready_ms": run_start - 100 - i, "primary_uid": i + 1,
                       "reviewer_uid": 1, "journal_key_count": 11}
                      for i in range(threads)],
        }
        header = ("timeStamp,elapsed,label,responseCode,responseMessage,threadName,"
                  "dataType,success,failureMessage,bytes,sentBytes,grpThreads,"
                  "allThreads,URL,Latency,IdleTime,Connect")
        warm_rows = [
            f"{run_start + 1000},20,business-chain:task-query,200,OK,t0,text,true,,0,0,1,1,,1,0,0",
            f"{run_start + 1000},15,business-step:task-query:task-list,200,OK,t0,text,true,,0,0,1,1,,1,0,0",
        ]
        formal_rows = [
            f"{warmup_end + 2000},30,business-chain:customer-query,200,OK,t0,text,true,,0,0,1,1,,2,0,0",
            f"{warmup_end + 2000},10,business-step:customer-query:customer-list,200,OK,t0,text,true,,0,0,1,1,,1,0,0",
            f"{warmup_end + 4000},40,business-chain:task-write,200,OK,t0,text,true,,0,0,1,1,,3,0,0",
            f"{warmup_end + 4000},12,business-step:task-write:task-create,200,OK,t0,text,true,,0,0,1,1,,1,0,0",
        ]
        warm_jtl = tmp / f"business-{threads}-warmup.jtl"
        formal_jtl = tmp / f"business-{threads}-formal.jtl"
        warm_jtl.write_text(header + "\n" + "\n".join(warm_rows) + "\n", encoding="utf-8")
        formal_jtl.write_text(header + "\n" + "\n".join(formal_rows) + "\n", encoding="utf-8")
        capture = tmp / "capture"
        capture.mkdir()
        pool = manifest["journal_pool"]
        sample_keys = [k for k in pool["windows"]["sample"]["keys"] if k["thread"] == 0]
        key = sample_keys[0]
        start = warmup_end + 5000
        journal_rows = [
            {"scenario": "journal-write", "window": "sample", "sample_type": "step",
             "step": "journal-create", "thread": 0, "iteration": key["iteration"],
             "key": key["key"], "business_date": manifest["day"], "user_id": key["user_id"],
             "role": "journal", "operation": "create", "code": 200, "success": 1,
             "elapsed_ms": 10, "started_ms": start, "ended_ms": start + 10, "error": "",
             "record_id": 7001, "content": f"create-{key['key']}-0"},
            {"scenario": "journal-write", "window": "sample", "sample_type": "step",
             "step": "journal-update", "thread": 0, "iteration": key["iteration"],
             "key": key["key"], "business_date": manifest["day"], "user_id": key["user_id"],
             "role": "journal", "operation": "update", "code": 200, "success": 1,
             "elapsed_ms": 10, "started_ms": start + 20, "ended_ms": start + 30, "error": "",
             "record_id": 7001, "content": f"update-{key['key']}-0"},
            {"scenario": "journal-write", "window": "sample", "sample_type": "step",
             "step": "journal-readback", "thread": 0, "iteration": key["iteration"],
             "key": key["key"], "business_date": manifest["day"], "user_id": key["user_id"],
             "role": "journal", "operation": "readback", "code": 200, "success": 1,
             "elapsed_ms": 10, "started_ms": start + 40, "ended_ms": start + 50, "error": "",
             "record_id": 7001, "content": f"update-{key['key']}-0"},
            {"scenario": "journal-write", "window": "sample", "sample_type": "chain",
             "step": "chain", "thread": 0, "iteration": key["iteration"], "key": key["key"],
             "business_date": manifest["day"], "user_id": key["user_id"], "role": "journal",
             "operation": "chain", "code": 200, "success": 1, "elapsed_ms": 50,
             "started_ms": start, "ended_ms": start + 50, "error": "", "record_id": 7001,
             "content": ""},
        ]
        fields = list(journal_rows[0].keys())
        with (capture / "samples-mixed-0.csv").open("w", encoding="utf-8", newline="\n") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields, lineterminator="\n")
            writer.writeheader()
            writer.writerows(journal_rows)
        manifest_path = tmp / "manifest.json"
        manifest_path.write_text(json.dumps(manifest, ensure_ascii=False), encoding="utf-8")
        baseline_path = tmp / "baseline.json"
        baseline_path.write_text(json.dumps(baseline, ensure_ascii=False), encoding="utf-8")
        evidence = {"tiers": {str(threads): {
            "threads": threads, "warmup_seconds": 60, "sample_seconds": 600,
            "window": window, "warmup_jtl": str(warm_jtl), "formal_jtl": str(formal_jtl),
            "capture_dir": str(capture), "manifest": str(manifest_path),
            "baseline": str(baseline_path),
        }}}
        return evidence, window, manifest, key

    def test_mixed_shared_window_and_jtl_metrics(self):
        with tempfile.TemporaryDirectory() as tmp:
            evidence, window, manifest, key = self.build_mixed_evidence(tmp)
            result = checks.check_mixed_native(evidence)
            self.assertTrue(result["ok"])
            tier = result["tiers"]["10"]
            self.assertEqual(tier["chain"]["count"], 2)
            self.assertEqual(tier["steps"]["task-write:task-create"]["count"], 1)
            self.assertEqual(tier["steps"]["customer-query:customer-list"]["count"], 1)
            self.assertEqual(tier["chain"]["throughput_per_s"], round(2 / 600.0, 3))
            self.assertTrue(tier["journal_checked"])
            self.assertEqual(tier["threads"], 10)

            late_ready = copy.deepcopy(evidence)
            late_ready["tiers"]["10"]["window"]["ready"][0]["ready_ms"] = window["run_start"] + 1
            with self.assertRaises(validate.ValidationError):
                checks.check_mixed_native(late_ready)

            bad_window = copy.deepcopy(evidence)
            bad_window["tiers"]["10"]["window"]["warmup_end"] += 1
            with self.assertRaises(validate.ValidationError):
                checks.check_mixed_native(bad_window)

            jtl = Path(evidence["tiers"]["10"]["formal_jtl"])
            original = jtl.read_text(encoding="utf-8")
            jtl.write_text(original + f"{window['run_start']},1,business-chain:task-query,200,OK,t0,text,true,,0,0,1,1,,1,0,0\n",
                           encoding="utf-8")
            with self.assertRaises(validate.ValidationError):
                checks.check_mixed_native(evidence)
            jtl.write_text(original + f"{window['warmup_end'] + 1},1,business-session-setup:10,200,OK,t0,text,true,,0,0,1,1,,1,0,0\n",
                           encoding="utf-8")
            with self.assertRaises(validate.ValidationError):
                checks.check_mixed_native(evidence)
            jtl.write_text(original, encoding="utf-8")

            bad_rows = list(checks._read_csv(Path(evidence["tiers"]["10"]["capture_dir"]) / "samples-mixed-0.csv"))
            shifted = copy.deepcopy(bad_rows)
            for row in shifted:
                if row["step"] in ("journal-create", "journal-update", "journal-readback"):
                    row["started_ms"] = str(window["warmup_end"] + 65000 + int(row["started_ms"].split(".")[0]) % 100)
                    row["ended_ms"] = str(int(row["started_ms"]) + 10)
            with self.assertRaises(validate.ValidationError):
                checks.check_journal_keys(
                    shifted, manifest, threads=10, warmup_seconds=60, sample_seconds=600,
                    expected_business_date=manifest["day"], window_metadata=window)


class RunReportTests(unittest.TestCase):
    def build_report(self):
        scenarios = {}
        metrics = {
            "chain": {"count": 100, "p95_ms": 50.0, "throughput_per_s": 100 / 600.0,
                      "error_rate": 0.0},
            "steps": {
                "step-a": {"count": 100, "p95_ms": 20.0, "throughput_per_s": 100 / 600.0,
                           "error_rate": 0.0},
                "step-b": {"count": 100, "p95_ms": 25.0, "throughput_per_s": 100 / 600.0,
                           "error_rate": 0.0},
            },
        }
        for scenario in validate.SCENARIOS:
            tiers = {}
            for tier in (10, 30, 50):
                tiers[str(tier)] = {
                    "threads": tier, "warmup_seconds": 60, "sample_seconds": 600,
                    "window_seconds": 600.0,
                    "sample_start_ms": 1_000_000, "sample_end_ms": 1_600_000,
                    "metrics": copy.deepcopy(metrics),
                    "aggregation": {"chain_metric_excludes_step_samples": True,
                                    "step_metric_separate": True,
                                    "no_double_count": True},
                }
            scenarios[scenario] = {
                "calibration": {"threads": 1, "warmup_seconds": 60, "sample_seconds": 600,
                                "window_seconds": 600.0,
                                "sample_start_ms": 1_000_000, "sample_end_ms": 1_600_000,
                                "metrics": copy.deepcopy(metrics),
                                "aggregation": {"chain_metric_excludes_step_samples": True,
                                                "step_metric_separate": True,
                                                "no_double_count": True}},
                "tiers": tiers,
            }
        return {"scenarios": scenarios}

    def test_run_report_pass_and_fail(self):
        report = self.build_report()
        result = checks.check_run_report(report)
        self.assertTrue(result["ok"])
        missing = copy.deepcopy(report)
        del missing["scenarios"]["task-query"]["tiers"]["10"]
        with self.assertRaises(validate.ValidationError):
            checks.check_run_report(missing)
        double_count = copy.deepcopy(report)
        double_count["scenarios"]["task-query"]["tiers"]["10"]["aggregation"]["no_double_count"] = False
        with self.assertRaises(validate.ValidationError):
            checks.check_run_report(double_count)
        bad_tp = copy.deepcopy(report)
        bad_tp["scenarios"]["task-query"]["tiers"]["10"]["metrics"]["chain"]["throughput_per_s"] = 10.0
        with self.assertRaises(validate.ValidationError):
            checks.check_run_report(bad_tp)


class StaticPlanTests(unittest.TestCase):
    def test_jmx_has_six_independent_scenarios(self):
        root = ET.parse(ROOT / "performance" / "business-flows.jmx").getroot()
        groups = {g.get("testname"): g for g in root.iter("ThreadGroup")}
        samplers = {s.get("testname"): s for s in root.iter("JSR223Sampler")}
        self.assertEqual(set(groups), set(validate.SCENARIOS))
        self.assertEqual(set(samplers), set(validate.SCENARIOS))
        for name, group in groups.items():
            threads = next(p.text for p in group.findall("stringProp")
                           if p.get("name") == "ThreadGroup.num_threads")
            self.assertIn("${__P(", threads)
            sampler = samplers[name]
            self.assertIn("flow.groovy", sampler.findtext("stringProp[@name='filename']") or "")
        flow = (HERE / "flow.groovy").read_text(encoding="utf-8")
        for token in ("/api/auth/login", "/api/tasks", "/api/journals/daily",
                      "/api/customers", "/api/tasks/${taskId}/review",
                      "/api/tasks/${taskId}/terminate", "calendarCapture",
                      "local_only", "PENDING_REVIEW", "IN_PROGRESS",
                      "TO_BE_CLOSED", "CLOSED"):
            self.assertIn(token, flow)


class EnvControlWiringTests(unittest.TestCase):
    def test_public_props_includes_session_and_profile(self):
        env_control = load_module("env_control_business_test",
                                  ROOT / "performance" / "gui" / "env_control.py")
        with tempfile.TemporaryDirectory() as tmp:
            tier = Path(tmp) / "business" / "10"
            out = tier / "out"
            props = env_control.public_props({"perfPassword": "p", "profile": "dev"},
                                             tier, out, "business-10")
            self.assertEqual(props["baseUrl"], "http://127.0.0.1:18080")
            self.assertEqual(props["dbPort"], "33306")
            self.assertEqual(props["dbName"], "runtime_test")
            self.assertEqual(props["profile"], "dev,loadtest")
            self.assertIn("baselineFile", props)


if __name__ == "__main__":
    unittest.main()
