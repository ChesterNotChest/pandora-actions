import csv
import hashlib
import http.server
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import checks
import report

office_fixture_spec = importlib.util.spec_from_file_location(
    "office_fixture_for_test", HERE / "fixture.py")
fixture = importlib.util.module_from_spec(office_fixture_spec)
office_fixture_spec.loader.exec_module(fixture)

spec = importlib.util.spec_from_file_location(
    "auth_fixture_for_office_test", ROOT / "performance" / "auth-tasks" / "fixture.py")
auth_fixture = importlib.util.module_from_spec(spec)
spec.loader.exec_module(auth_fixture)


def built_manifest(user_count=200):
    manifest = auth_fixture.build_manifest(user_count)
    founder_id, read_probe_id = fixture.derive_ids(user_count)
    cursor = 1
    for i in range(user_count):
        uid = i + 1
        bucket = i % 3
        count = fixture.HISTORY[bucket]
        ids = list(range(cursor, cursor + count))
        cursor += count
        acc = manifest["accounts"][str(uid)]
        acc["history"] = count
        acc["unread"] = fixture.UNREAD[bucket]
        acc["notification_ids"] = ids
        acc["unread_ids"] = ids[:fixture.UNREAD[bucket]]
        acc["customer_id"] = uid
    probe_ids = list(range(cursor, cursor + 100))
    manifest["accounts"][str(founder_id)] = dict(
        role="founder", bucket=0, history=0, unread=0,
        notification_ids=[], unread_ids=[])
    manifest["accounts"][str(read_probe_id)] = dict(
        role="read-probe", bucket=1, history=100, unread=100,
        notification_ids=probe_ids, unread_ids=probe_ids)
    manifest["founder_id"] = founder_id
    manifest["read_probe_id"] = read_probe_id
    manifest["customers"] = {str(uid): uid for uid in range(1, user_count + 1)}
    manifest["expected_trigger_recipients"] = [founder_id]
    counts = dict(manifest["counts"])
    comment_total = sum((20 // 2, 100 // 2, 500 // 2)[i % 3] for i in range(user_count))
    counts.update(app_user=user_count + 2, journal=user_count + 1,
                  notification=counts["notification"] + 100,
                  notification_user=counts["notification_user"] + 100)
    manifest["counts"] = counts
    baseline = dict(day=manifest["day"], department=counts["department"],
                    team=counts["team"], app_user=user_count + 2, auth_session=0,
                    journal=user_count + 1, task=user_count * 60,
                    task_user=user_count * 60, comment=comment_total + 100,
                    notification=counts["notification"],
                    notification_user=counts["notification_user"],
                    customer=user_count, customer_user=user_count, liaison=0,
                    founder_id=founder_id, read_probe_id=read_probe_id,
                    unread_probe=100)
    return manifest, baseline


class OfficeFixtureTests(unittest.TestCase):
    def test_ids_are_derived_without_collision(self):
        self.assertEqual(fixture.derive_ids(200), (201, 202))
        self.assertEqual(fixture.derive_ids(50), (51, 52))
        manifest, baseline = built_manifest(200)
        self.assertEqual(len(manifest["accounts"]), 202)
        self.assertEqual(manifest["founder_id"], 201)
        self.assertEqual(manifest["read_probe_id"], 202)
        self.assertNotIn("201", manifest["customers"])
        self.assertEqual(len(manifest["customers"]), 200)
        self.assertEqual(len(manifest["accounts"]["201"]["notification_ids"]), 0)
        self.assertEqual(len(manifest["accounts"]["202"]["unread_ids"]), 100)
        checks.check_baseline(baseline, manifest)
        self.assertEqual(baseline["notification"], 41140)
        self.assertEqual(baseline["customer_user"], 200)

    def test_legacy_fifty_manifest_ids(self):
        manifest, baseline = built_manifest(50)
        self.assertEqual(manifest["founder_id"], 51)
        self.assertEqual(manifest["read_probe_id"], 52)
        self.assertEqual(baseline["app_user"], 52)
        checks.check_baseline(baseline, manifest)


def find_jmeter():
    bin_dir = ROOT / "outputs" / "tools" / "apache-jmeter-5.6.3" / "bin"
    local = bin_dir / ("jmeter.bat" if os.name == "nt" else "jmeter")
    for candidate in (os.environ.get("JMETER_BIN"), str(local),
                      str(bin_dir / "jmeter"), str(bin_dir / "jmeter.bat"),
                      "/opt/jmeter/bin/jmeter"):
        if candidate and Path(candidate).exists():
            return str(candidate)
    return None


class OfficeCalendarHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        return

    def _calendar(self, version):
        body = json.dumps({"success": True, "data": {
            "page": 0, "size": 100, "total": 24, "last": True,
            "items": [{"id": item, "name": f"task-{version}-{item}"}
                      for item in range(1, 25)]}}, separators=(",", ":")).encode("utf-8")
        return body, '"' + hashlib.sha256(body).hexdigest() + '"'

    def do_GET(self):
        if self.path.startswith("/api/tasks"):
            self.server.requests.append(self.headers.get("If-None-Match"))
            count = len(self.server.requests)
            if count == 1:
                body, etag = self._calendar("a")
                self.server.first_etag = etag
                self.send_response(200)
            elif count == 2 and self.headers.get("If-None-Match") == self.server.etag:
                body, etag = b"", self.server.etag
                self.send_response(304)
            elif count == 3 and self.headers.get("If-None-Match") == self.server.etag:
                body, etag = self._calendar("b")
                self.send_response(200)
            elif self.headers.get("If-None-Match") == self.server.etag:
                body, etag = b"", self.server.etag
                self.send_response(304)
            else:
                body, etag = self._calendar("c")
                self.send_response(200)
            self.server.etag = etag
            self.send_header("ETag", etag)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if body:
                self.wfile.write(body)
            return
        self.send_response(404)
        self.end_headers()


class OfficeCalendarContractTests(unittest.TestCase):
    def setUp(self):
        self.jmeter = find_jmeter()
        if not self.jmeter:
            self.skipTest("JMeter 5.6.3 binary not available")

    def command(self, args):
        if os.name == "nt" and self.jmeter.lower().endswith(".bat"):
            return ["cmd", "/c", self.jmeter] + args
        return [self.jmeter] + args

    def test_stable_accepts_first_full_and_changed_200_then_304(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), OfficeCalendarHandler)
        server.requests = []
        server.etag = ""
        server.first_etag = ""
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base_url = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            with tempfile.TemporaryDirectory() as temp:
                tmp = Path(temp)
                capture = tmp / "capture"
                state = tmp / "state"
                capture.mkdir()
                state.mkdir()
                manifest = tmp / "manifest.json"
                manifest.write_text(json.dumps({
                    "page_size": 20,
                    "month_start": "2026-11-30T16:00:00.000Z",
                    "month_end": "2026-12-31T15:59:59.999Z",
                    "accounts": {"1": {
                        "role": "employee", "calendar_ids": list(range(1, 25)),
                    }},
                }), encoding="utf-8")
                jmx = tmp / "office-calendar.jmx"
                flow = str(HERE / "flow.groovy")
                jmx.write_text('''<?xml version="1.0" encoding="UTF-8"?>
<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3"><hashTree>
<TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="office-calendar" enabled="true">
<elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" enabled="true"><collectionProp name="Arguments.arguments"/></elementProp>
<boolProp name="TestPlan.functional_mode">false</boolProp><boolProp name="TestPlan.serialize_threadgroups">false</boolProp></TestPlan><hashTree>
<ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="mixed-calendar" enabled="true">
<elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" enabled="true"><boolProp name="LoopController.continue_forever">false</boolProp><stringProp name="LoopController.loops">3</stringProp></elementProp>
<stringProp name="ThreadGroup.num_threads">1</stringProp><stringProp name="ThreadGroup.ramp_time">0</stringProp><boolProp name="ThreadGroup.scheduler">false</boolProp><stringProp name="ThreadGroup.duration"></stringProp><stringProp name="ThreadGroup.on_sample_error">continue</stringProp></ThreadGroup><hashTree>
<JSR223Sampler guiclass="TestBeanGUI" testclass="JSR223Sampler" testname="task-calendar-stable" enabled="true">
<stringProp name="scriptLanguage">groovy</stringProp><stringProp name="filename">FLOW_PATH</stringProp><stringProp name="parameters"></stringProp><stringProp name="cacheKey">office-calendar</stringProp><stringProp name="script"></stringProp></JSR223Sampler><hashTree/>
</hashTree></hashTree></hashTree></jmeterTestPlan>'''.replace("FLOW_PATH", flow), encoding="utf-8")
                jtl = tmp / "office-calendar.jtl"
                props = {
                    "baseUrl": base_url, "window": "warmup", "captureDir": str(capture),
                    "stateDir": str(state), "manifestFile": str(manifest), "uid": 1,
                    "flowScript": flow,
                }
                args = [
                    "-n", "-t", str(jmx), "-l", str(jtl), "-j", str(tmp / "office.log"),
                    "-Jjmeter.save.saveservice.thread_counts=true",
                ] + [f"-J{k}={v}" for k, v in props.items()]
                env = os.environ.copy()
                env["PERF_PASSWORD"] = "synthetic-password"
                result = subprocess.run(self.command(args), cwd=str(ROOT), env=env,
                                        capture_output=True, text=True, timeout=120)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                with jtl.open(encoding="utf-8", newline="") as stream:
                    jtl_rows = list(csv.DictReader(stream))
                self.assertEqual(len(jtl_rows), 3, jtl_rows)
                self.assertTrue(all(row["success"] == "true" for row in jtl_rows), jtl_rows)
                self.assertEqual([row["responseCode"] for row in jtl_rows], ["200", "304", "200"])
                self.assertEqual(server.requests, [None, server.first_etag, server.first_etag])
        finally:
            server.shutdown()
            server.server_close()


class OfficeReportMetricTests(unittest.TestCase):
    def test_finish_timestamp_uses_real_start_to_end(self):
        rows = [dict(utc_ms="2020", elapsed_ms="20", error=""),
                dict(utc_ms="2015", elapsed_ms="5", error="")]
        self.assertAlmostEqual(report.actual_seconds(rows), 0.02)
        result = report.stats([20.0, 5.0], report.actual_seconds(rows), 1)
        self.assertEqual(result["error_pct"], 50.0)
        self.assertEqual(result["rps"], 100.0)


if __name__ == "__main__":
    unittest.main()
