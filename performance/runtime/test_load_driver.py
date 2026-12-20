"""Real HTTP samples through load.jmx/load.groovy against a local stub server."""
import csv
import hashlib
import http.server
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import load


def find_jmeter():
    bin_dir = ROOT / "outputs" / "tools" / "apache-jmeter-5.6.3" / "bin"
    local = bin_dir / ("jmeter.bat" if os.name == "nt" else "jmeter")
    candidates = [
        os.environ.get("JMETER_BIN"),
        str(local),
        str(bin_dir / "jmeter"),
        str(bin_dir / "jmeter.bat"),
        "/opt/jmeter/bin/jmeter",
    ]
    for candidate in candidates:
        if candidate and Path(candidate).exists():
            return str(candidate)
    return None


class StubHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        return

    def _json(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(length).decode("utf-8")) if length else {}
        if self.path == "/api/auth/login":
            username = body.get("username", "")
            self._json(200, {"success": True, "data": {"token": "perf-" + username}})
            return
        self._json(404, {"success": False})

    def do_GET(self):
        if self.path == "/api/auth/me":
            token = self.headers.get("Authorization", "").replace("Bearer perf-", "")
            uid = int(token.replace("perf", "")) if token.startswith("perf") else 0
            self._json(200, {"success": True, "data": {
                "user": {"userId": uid, "username": f"perf{uid}"}}})
            return
        if self.path.startswith("/api/notifications?"):
            items = [{"id": i, "title": "t", "occurredAt": "2026-01-01T00:00:00.000Z"}
                     for i in range(1, 21)]
            self._json(200, {"success": True, "data": {
                "page": 0, "size": 20, "total": 20, "last": True, "items": items}})
            return
        self._json(404, {"success": False})


class InvalidationHandler(StubHandler):
    def _uid(self):
        token = self.headers.get("Authorization", "").replace("Bearer perf-", "")
        return int(token.replace("perf", "")) if token.startswith("perf") else 0

    def _conditional(self, body):
        etag = '"' + hashlib.sha256(body).hexdigest() + '"'
        if self.headers.get("If-None-Match") == etag:
            self.send_response(304)
            self.send_header("ETag", etag)
            self.end_headers()
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("ETag", etag)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        state = self.server.state
        uid = self._uid()
        if self.path.startswith("/api/tasks"):
            with state["lock"]:
                changed = state["task_changed"]
            if uid == 2 and changed:
                ids = list(range(62, 85))
            elif uid == 2:
                ids = list(range(61, 85))
            else:
                ids = list(range(1, 25))
            payload = {"success": True, "data": {
                "page": 0, "size": 100, "total": len(ids), "last": True,
                "items": [{"id": item} for item in ids]}}
            self._conditional(json.dumps(payload, separators=(",", ":")).encode("utf-8"))
            return
        if self.path.startswith("/api/notifications"):
            with state["lock"]:
                changed = state["notification_changed"]
            history = 20 if uid == 1 else 100
            total = history + 1 if (uid == 1 and changed) else history
            items = [{"id": 10041 if (uid == 1 and changed) else 1}]
            payload = {"success": True, "data": {
                "page": 0, "size": 20, "total": total, "last": total <= 20,
                "items": items}}
            baseline_request = uid == 1 and self.headers.get("If-None-Match") is None
            if baseline_request:
                time.sleep(0.5)
            self._conditional(json.dumps(payload, separators=(",", ":")).encode("utf-8"))
            if baseline_request:
                with state["lock"]:
                    state["owner_baseline_done_at"] = time.monotonic()
            return
        super().do_GET()

    def do_PUT(self):
        length = int(self.headers.get("Content-Length", "0"))
        if length:
            self.rfile.read(length)
        uid = self._uid()
        if self.path == "/api/tasks/61" and uid == 2:
            with self.server.state["lock"]:
                self.server.state["task_changed"] = True
                self.server.state["notification_changed"] = True
                self.server.state["edits"].append((uid, self.path))
                self.server.state["mutation_at"] = time.monotonic()
            self._json(200, {"success": True, "data": {"task": {"status": "PENDING_REVIEW"}}})
            return
        self._json(403, {"success": False})


class LoadDriverTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        jmeter = find_jmeter()
        if not jmeter:
            raise unittest.SkipTest("JMeter 5.6.3 binary not available")
        cls.jmeter = jmeter

    def command(self, args):
        if os.name == "nt" and self.jmeter.lower().endswith(".bat"):
            return ["cmd", "/c", self.jmeter] + args
        return [self.jmeter] + args

    def run_action(self, base_url, tmp, action, threads, state_dir, extra_props=None):
        capture = tmp / action
        capture.mkdir(parents=True, exist_ok=True)
        jtl = tmp / f"{action}.jtl"
        manifest = tmp / "manifest.json"
        if not manifest.exists():
            manifest.write_text("{}\n", encoding="utf-8")
        props = {
            "baseUrl": base_url, "window": f"{action}-1", "captureDir": str(capture),
            "stateDir": str(state_dir), "manifestFile": str(manifest),
            "flowScript": str(HERE / "load.groovy"), f"{action}_threads": threads,
        }
        props.update(extra_props or {})
        args = [
            "-n", "-t", str(HERE / "load.jmx"), "-l", str(jtl),
            "-j", str(tmp / f"{action}.log"),
            "-Jjmeter.save.saveservice.thread_counts=true",
        ] + [f"-J{k}={v}" for k, v in props.items()]
        env = os.environ.copy()
        env["PERF_PASSWORD"] = "synthetic-password"
        result = subprocess.run(self.command(args), cwd=str(ROOT), env=env,
                                capture_output=True, text=True, timeout=120)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        rows = []
        for path in sorted(capture.glob("samples-*.csv")):
            with path.open(encoding="utf-8", newline="") as stream:
                rows.extend(csv.DictReader(stream))
        with jtl.open(encoding="utf-8", newline="") as stream:
            jtl_rows = list(csv.DictReader(stream))
        return rows, jtl_rows

    def test_real_http_samples_and_jtl_rows(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), StubHandler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base_url = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            with tempfile.TemporaryDirectory() as temp:
                tmp = Path(temp)
                state_dir = tmp / "state"
                state_dir.mkdir()
                login_rows, login_jtl = self.run_action(base_url, tmp, "login", 2, state_dir)
                self.assertEqual(len(login_rows), 2)
                self.assertEqual({r["label"] for r in login_rows}, {"login"})
                self.assertEqual({r["status"] for r in login_rows}, {"200"})
                self.assertTrue(all(r["error"] == "" for r in login_rows))
                self.assertTrue(all(float(r["elapsed_ms"]) > 0 for r in login_rows))
                self.assertTrue(all(int(r["utc_ms"]) > 0 for r in login_rows))
                login_real = [r for r in login_jtl if r["label"] == "login"]
                self.assertEqual(len(login_real), 2)
                self.assertTrue(all(r["success"] == "true" and float(r["elapsed"]) > 0
                                    for r in login_real))
                self.assertTrue(all(r["threadName"].startswith("runtime-login") for r in login_real))
                csv_elapsed = sorted(float(r["elapsed_ms"]) for r in login_rows)
                jtl_elapsed = sorted(float(r["elapsed"]) for r in login_real)
                self.assertTrue(all(abs(a - b) <= 5 for a, b in zip(csv_elapsed, jtl_elapsed)),
                                (csv_elapsed, jtl_elapsed))
                self.assertEqual({int(r["utc_ms"]) for r in login_rows},
                                 {int(r["timeStamp"]) for r in login_real})

                probe_rows, probe_jtl = self.run_action(base_url, tmp, "probe", 2, state_dir)
                self.assertEqual(len(probe_rows), 2)
                self.assertEqual({r["label"] for r in probe_rows}, {"auth-me-probe"})
                self.assertEqual({r["error"] for r in probe_rows}, {""})
                probe_real = [r for r in probe_jtl if r["label"] == "auth-me-probe"]
                self.assertEqual(len(probe_real), 2)
                self.assertTrue(all(r["success"] == "true" for r in probe_real))
                self.assertTrue(all(r["threadName"].startswith("runtime-probe") for r in probe_real))
        finally:
            server.shutdown()
            server.server_close()

    def test_auth_business_jtl_uses_real_http_timing(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), StubHandler)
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
                manifest.write_text(json.dumps({"page_size": 20, "accounts": {
                    "1": {"role": "employee"}, "2": {"role": "employee"}}}), encoding="utf-8")
                jtl = tmp / "auth.jtl"
                props = {
                    "baseUrl": base_url, "window": "login", "captureDir": str(capture),
                    "stateDir": str(state), "manifestFile": str(manifest),
                    "flowScript": str(ROOT / "performance" / "auth-tasks" / "flow.groovy"),
                    "login_threads": 2, "login_loops": 1,
                }
                args = [
                    "-n", "-t", str(ROOT / "performance" / "auth-tasks.jmx"),
                    "-l", str(jtl), "-j", str(tmp / "auth.log"),
                    "-Jjmeter.save.saveservice.thread_counts=true",
                ] + [f"-J{k}={v}" for k, v in props.items()]
                env = os.environ.copy()
                env["PERF_PASSWORD"] = "synthetic-password"
                result = subprocess.run(self.command(args), cwd=str(ROOT), env=env,
                                        capture_output=True, text=True, timeout=120)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                with jtl.open(encoding="utf-8", newline="") as stream:
                    jtl_rows = list(csv.DictReader(stream))
                rows = []
                for path in sorted(capture.glob("samples-*.csv")):
                    with path.open(encoding="utf-8", newline="") as stream:
                        rows.extend(csv.DictReader(stream))
                for label in ("login-batch", "auth-me-probe"):
                    real = [r for r in jtl_rows if r["label"] == label]
                    csv_rows = [r for r in rows if r["label"] == label]
                    self.assertEqual(len(real), 2, label)
                    self.assertEqual(len(csv_rows), 2, label)
                    self.assertTrue(all(r["success"] == "true" for r in real), label)
                    csv_elapsed = sorted(float(r["elapsed_ms"]) for r in csv_rows)
                    jtl_elapsed = sorted(float(r["elapsed"]) for r in real)
                    self.assertTrue(all(abs(a - b) <= 5 for a, b in zip(csv_elapsed, jtl_elapsed)),
                                    (label, csv_elapsed, jtl_elapsed))
        finally:
            server.shutdown()
            server.server_close()

    def test_invalidation_group_mutates_once_and_waits_for_employee_edit(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), InvalidationHandler)
        server.state = {"lock": threading.Lock(), "task_changed": False,
                        "notification_changed": False, "edits": [],
                        "owner_baseline_done_at": None, "mutation_at": None}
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
                    "user_count": 200, "day": "2026-12-18",
                    "start_iso": "2026-12-17T17:00:00.000Z",
                    "end_iso": "2026-12-17T19:00:00.000Z",
                    "month_start": "2026-11-30T16:00:00.000Z",
                    "month_end": "2026-12-31T15:59:59.999Z",
                    "last_notification_id": 10040,
                    "history": [20, 100, 500], "unread": [5, 20, 100],
                }), encoding="utf-8")
                samplers = ["login", "task-calendar-full", "notifications-full",
                            "edit", "task-calendar-changed", "notifications-changed"]
                blocks = "".join(
                    f'''<JSR223Sampler guiclass="TestBeanGUI" testclass="JSR223Sampler" testname="{name}" enabled="true">
<stringProp name="scriptLanguage">groovy</stringProp><stringProp name="filename">FLOW_PATH</stringProp>
<stringProp name="parameters"></stringProp><stringProp name="cacheKey">invalidation</stringProp>
<stringProp name="script"></stringProp></JSR223Sampler>''' + ('''<hashTree>
<SyncTimer guiclass="TestBeanGUI" testclass="SyncTimer" testname="基线同步" enabled="true">
<intProp name="groupSize">2</intProp><longProp name="timeoutInMs">30000</longProp>
<intProp name="groupSize">0</intProp><longProp name="timeoutInMs">0</longProp>
</SyncTimer><hashTree/></hashTree>''' if name == "edit" else "<hashTree/>")
                    for name in samplers)
                jmx = tmp / "invalidation.jmx"
                jmx.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3"><hashTree>
<TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="invalidation" enabled="true">
<elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" enabled="true"><collectionProp name="Arguments.arguments"/></elementProp>
<boolProp name="TestPlan.functional_mode">false</boolProp><boolProp name="TestPlan.serialize_threadgroups">false</boolProp></TestPlan><hashTree>
<ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="runtime-invalidated" enabled="true">
<elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" enabled="true"><boolProp name="LoopController.continue_forever">false</boolProp><stringProp name="LoopController.loops">1</stringProp></elementProp>
<stringProp name="ThreadGroup.num_threads">2</stringProp><stringProp name="ThreadGroup.ramp_time">0</stringProp><boolProp name="ThreadGroup.scheduler">false</boolProp><stringProp name="ThreadGroup.duration"></stringProp><stringProp name="ThreadGroup.on_sample_error">continue</stringProp></ThreadGroup>
<hashTree>{blocks}</hashTree></hashTree></hashTree></jmeterTestPlan>'''.replace(
                    "FLOW_PATH", str(HERE / "load.groovy")), encoding="utf-8")
                jtl = tmp / "invalidation.jtl"
                props = {
                    "baseUrl": base_url, "window": "runtime-invalidation",
                    "captureDir": str(capture), "stateDir": str(state),
                    "manifestFile": str(manifest),
                    "flowScript": str(HERE / "load.groovy"),
                }
                args = [
                    "-n", "-t", str(jmx), "-l", str(jtl), "-j", str(tmp / "invalidation.log"),
                    "-Jjmeter.save.saveservice.thread_counts=true",
                ] + [f"-J{k}={v}" for k, v in props.items()]
                env = os.environ.copy()
                env["PERF_PASSWORD"] = "synthetic-password"
                result = subprocess.run(self.command(args), cwd=str(ROOT), env=env,
                                        capture_output=True, text=True, timeout=120)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                with jtl.open(encoding="utf-8", newline="") as stream:
                    jtl_rows = list(csv.DictReader(stream))
                rows = [row for row in jtl_rows if row["label"] != "session-setup"]
                self.assertTrue(all(row["success"] == "true" for row in rows), rows)
                self.assertEqual(sorted(row["label"] for row in rows), sorted([
                    "login", "login", "task-calendar-full", "task-calendar-full",
                    "notifications-full", "notifications-full", "edit",
                    "task-calendar-changed", "task-calendar-changed",
                    "notifications-changed", "notifications-changed",
                ]), rows)
                self.assertEqual([row["responseCode"] for row in rows
                                  if row["label"] == "edit"], ["200"])
                changed = {row["threadName"].rsplit("-", 1)[-1]: row["responseCode"]
                           for row in rows if row["label"] == "notifications-changed"}
                self.assertEqual(changed, {"1": "200", "2": "304"})
                self.assertEqual(sorted(row["responseCode"] for row in rows
                                        if row["label"] == "task-calendar-changed"),
                                 ["200", "304"])
                self.assertEqual(server.state["edits"], [(2, "/api/tasks/61")])
                self.assertIsNotNone(server.state["owner_baseline_done_at"])
                self.assertIsNotNone(server.state["mutation_at"])
                self.assertGreaterEqual(server.state["mutation_at"],
                                        server.state["owner_baseline_done_at"])
                captured = []
                for path in sorted(capture.glob("samples-*.csv")):
                    with path.open(encoding="utf-8", newline="") as stream:
                        captured.extend(csv.DictReader(stream))
                edit_capture = [row for row in captured if row["label"] == "edit"]
                self.assertEqual(len(edit_capture), 1)
                self.assertEqual((edit_capture[0]["status"], edit_capture[0]["error"]),
                                 ("200", ""))
        finally:
            server.shutdown()
            server.server_close()

    def test_single_thread_cli_mutation_action_still_edits(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), InvalidationHandler)
        server.state = {"lock": threading.Lock(), "task_changed": False,
                        "notification_changed": False, "edits": [],
                        "owner_baseline_done_at": None, "mutation_at": None}
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base_url = f"http://127.0.0.1:{server.server_address[1]}"
        try:
            with tempfile.TemporaryDirectory() as temp:
                tmp = Path(temp)
                state = tmp / "state"
                state.mkdir()
                (tmp / "manifest.json").write_text(json.dumps({
                    "user_count": 200, "day": "2026-12-18",
                    "start_iso": "2026-12-17T17:00:00.000Z",
                    "end_iso": "2026-12-17T19:00:00.000Z",
                    "month_start": "2026-11-30T16:00:00.000Z",
                    "month_end": "2026-12-31T15:59:59.999Z",
                    "last_notification_id": 10040,
                    "history": [20, 100, 500], "unread": [5, 20, 100],
                }), encoding="utf-8")
                login_rows, _ = self.run_action(
                    base_url, tmp, "login", 1, state, {"userIndex": 1})
                self.assertEqual(login_rows[0]["error"], "")
                rows, jtl_rows = self.run_action(
                    base_url, tmp, "mutation", 1, state, {"userIndex": 1})
                self.assertEqual(len(rows), 1)
                self.assertEqual((rows[0]["label"], rows[0]["status"], rows[0]["error"]),
                                 ("edit", "200", ""))
                real = [row for row in jtl_rows if row["label"] == "edit"]
                self.assertEqual(len(real), 1)
                self.assertEqual((real[0]["responseCode"], real[0]["success"]), ("200", "true"))
                self.assertEqual(server.state["edits"], [(2, "/api/tasks/61")])
                self.assertTrue((state / "mutation-done.json").exists())
        finally:
            server.shutdown()
            server.server_close()

    def test_office_flow_jtl_uses_real_http_timing(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), StubHandler)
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
                    "user_count": 200, "founder_id": 201, "read_probe_id": 202,
                    "customers": {str(i): i for i in range(1, 201)},
                    "accounts": {"1": {"role": "employee", "bucket": 0, "history": 20,
                                       "unread": 5, "notification_ids": list(range(1, 21)),
                                       "unread_ids": list(range(1, 6))}},
                }), encoding="utf-8")
                jmx = tmp / "office-one.jmx"
                flow = str(ROOT / "performance" / "office" / "flow.groovy")
                jmx.write_text('''<?xml version="1.0" encoding="UTF-8"?>
<jmeterTestPlan version="1.2" properties="5.0" jmeter="5.6.3"><hashTree>
<TestPlan guiclass="TestPlanGui" testclass="TestPlan" testname="office-one" enabled="true">
<elementProp name="TestPlan.user_defined_variables" elementType="Arguments" guiclass="ArgumentsPanel" testclass="Arguments" enabled="true"><collectionProp name="Arguments.arguments"/></elementProp>
<boolProp name="TestPlan.functional_mode">false</boolProp><boolProp name="TestPlan.serialize_threadgroups">false</boolProp></TestPlan><hashTree>
<ThreadGroup guiclass="ThreadGroupGui" testclass="ThreadGroup" testname="notifications-list" enabled="true">
<elementProp name="ThreadGroup.main_controller" elementType="LoopController" guiclass="LoopControlPanel" testclass="LoopController" enabled="true"><boolProp name="LoopController.continue_forever">false</boolProp><stringProp name="LoopController.loops">1</stringProp></elementProp>
<stringProp name="ThreadGroup.num_threads">1</stringProp><stringProp name="ThreadGroup.ramp_time">0</stringProp><boolProp name="ThreadGroup.scheduler">false</boolProp><stringProp name="ThreadGroup.duration"></stringProp><stringProp name="ThreadGroup.on_sample_error">continue</stringProp></ThreadGroup><hashTree>
<JSR223Sampler guiclass="TestBeanGUI" testclass="JSR223Sampler" testname="notifications-list" enabled="true">
<stringProp name="scriptLanguage">groovy</stringProp><stringProp name="filename">FLOW_PATH</stringProp><stringProp name="parameters"></stringProp><stringProp name="cacheKey">office-one</stringProp><stringProp name="script"></stringProp></JSR223Sampler><hashTree/>
</hashTree></hashTree></hashTree></jmeterTestPlan>'''.replace("FLOW_PATH", flow), encoding="utf-8")
                jtl = tmp / "office.jtl"
                props = {
                    "baseUrl": base_url, "window": "measure", "captureDir": str(capture),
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
                rows = []
                for path in sorted(capture.glob("samples-*.csv")):
                    with path.open(encoding="utf-8", newline="") as stream:
                        rows.extend(csv.DictReader(stream))
                real = [r for r in jtl_rows if r["label"] == "notifications-list"]
                csv_rows = [r for r in rows if r["label"] == "notifications-list"]
                self.assertEqual(len(real), 1)
                self.assertEqual(len(csv_rows), 1)
                self.assertEqual(real[0]["success"], "true")
                self.assertLessEqual(abs(float(real[0]["elapsed"]) -
                                         float(csv_rows[0]["elapsed_ms"])), 5)
                self.assertLessEqual(abs(int(real[0]["timeStamp"]) + int(real[0]["elapsed"]) -
                                         int(csv_rows[0]["utc_ms"])), 5)
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main()
