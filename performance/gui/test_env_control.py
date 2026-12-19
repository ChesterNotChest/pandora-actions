import csv
import html
import importlib.util
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
spec = importlib.util.spec_from_file_location("env_control_for_test", HERE / "env_control.py")
env_control = importlib.util.module_from_spec(spec)
spec.loader.exec_module(env_control)


class EnvControlTests(unittest.TestCase):
    def test_public_props_uses_out_push_sink(self):
        with tempfile.TemporaryDirectory() as tmp:
            tier = Path(tmp) / "office" / "10"
            out = tier / "out"
            props = env_control.public_props({"perfPassword": "p"}, tier, out, "office-10")
            self.assertEqual(props["pushSink"], str(out / "push-sink.jsonl"))

    def test_clear_prepared_markers(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp)
            (run / "prepared-office-10.ok").write_text("ok", encoding="utf-8")
            (run / "prepared-office-10.failed").write_text("failed", encoding="utf-8")
            (run / "keep.txt").write_text("keep", encoding="utf-8")
            env_control.clear_prepared_markers(run)
            self.assertFalse((run / "prepared-office-10.ok").exists())
            self.assertFalse((run / "prepared-office-10.failed").exists())
            self.assertTrue((run / "keep.txt").exists())

    def test_setup_clears_stale_markers(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp)
            (run / "prepared-office-10.ok").write_text("ok", encoding="utf-8")
            (run / "prepared-office-10.failed").write_text("failed", encoding="utf-8")
            with mock.patch.object(env_control, "dc"), \
                    mock.patch.object(env_control, "baseline_migrate"), \
                    mock.patch.object(env_control, "organization_preflight"), \
                    mock.patch.object(env_control, "start_app"), \
                    mock.patch("builtins.print"):
                env_control.cmd_setup(SimpleNamespace(run=str(run)))
            self.assertFalse((run / "prepared-office-10.ok").exists())
            self.assertFalse((run / "prepared-office-10.failed").exists())
            self.assertTrue((run / "state.json").exists())

    def test_pid_alive_does_not_terminate_process(self):
        proc = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(10)"])
        try:
            self.assertTrue(env_control.pid_alive(proc.pid))
            self.assertIsNone(proc.poll())
        finally:
            proc.terminate()
            proc.wait(timeout=5)

    def test_first_pool_row_requires_data(self):
        with tempfile.TemporaryDirectory() as tmp:
            pool = Path(tmp) / "pool.csv"
            pool.write_text("tick,utc_ms\n", encoding="utf-8")
            self.assertFalse(env_control.first_pool_row(pool))
            pool.write_text("tick,utc_ms\n1,2\n", encoding="utf-8")
            self.assertTrue(env_control.first_pool_row(pool))

    def test_reconcile_reads_out_push_sink(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp)
            tier = run / "office" / "10"
            out = tier / "out"
            capture = tier / "capture"
            out.mkdir(parents=True)
            capture.mkdir(parents=True)
            (run / "state.json").write_text("{}", encoding="utf-8")
            (tier / "manifest.json").write_text(
                '{"founder_id": 51}', encoding="utf-8")
            (capture / "triggers-1.csv").write_text(
                "utc_ms,liaison_id,customer_id,author_uid\n1000,7,1,1\n", encoding="utf-8")
            (out / "push-sink.jsonl").write_text(
                '{"kind":"entry","notificationId":9,"recipientUserId":51,"atMs":1001,"committed":true}\n'
                '{"kind":"result","notificationId":9,"recipientUserId":51,"attempt":1,"outcome":"success","startedMs":1002}\n',
                encoding="utf-8")
            rows = [{"liaison_id": 7, "author_user_id": 1, "status": "PENDING",
                     "notification_id": 9, "event_type": "CUSTOMER_LIAISON_REQUESTED",
                     "target_type": "CUSTOMER_LIAISON", "target_id": 7, "recipients": "51"}]
            with mock.patch.object(env_control, "db_query", return_value=rows), \
                    mock.patch("builtins.print"):
                env_control.cmd_reconcile(SimpleNamespace(
                    run=str(run), domain="office", tier="10"))
            self.assertFalse((tier / "push-sink.jsonl").exists())
            self.assertTrue((tier / "reconciliation.json").exists())

    def test_task_fetch_window_writes_windows_csv(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = Path(tmp)
            (run / "state.json").write_text('{"collectorPassword": "secret"}', encoding="utf-8")
            tier = run / "index" / "1"
            tier.mkdir(parents=True)
            with mock.patch.object(env_control, "task_fetch_count",
                                   side_effect=[100, 105]), \
                    mock.patch("builtins.print"):
                env_control.cmd_task_fetch(SimpleNamespace(
                    run=str(run), domain="index", tier="1",
                    window="index-replay", edge="start"))
                env_control.cmd_task_fetch(SimpleNamespace(
                    run=str(run), domain="index", tier="1",
                    window="index-replay", edge="end"))
            with (tier / "windows.csv").open(encoding="utf-8") as stream:
                rows = list(csv.DictReader(stream))
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]["window"], "index-replay")
            self.assertEqual(int(rows[0]["task_fetch"]), 5)
            self.assertEqual(list(rows[0]), ["window", "phase", "vu", "start_ms", "end_ms",
                                             "duration_s", "task_fetch", "exit"])
            state = env_control.load_state(run)
            self.assertEqual(state["indexTaskFetch"], {})

    def test_sql_sampler_early_exit_fails_without_first_data(self):
        class Exited:
            pid = 999991

            def poll(self):
                return 1

        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "out"
            state = {"collectorPassword": "secret"}
            with mock.patch.object(env_control, "stop_sql_sampler"), \
                    mock.patch.object(env_control, "sql_marker"), \
                    mock.patch.object(env_control.subprocess, "Popen", return_value=Exited()):
                with self.assertRaises(RuntimeError):
                    env_control.start_sql_sampler(state, out, "window")
            self.assertIsNone(state["sqlPid"])
            self.assertIsNone(state["sqlOut"])
            self.assertIsNone(state["sqlWindow"])


class UnifiedPlanTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = ET.parse(HERE / "完整性能测试.jmx").getroot()
        cls.flow = (ROOT / "performance" / "office" / "flow.groovy").read_text(encoding="utf-8")
        cls.jmx_text = html.unescape((HERE / "完整性能测试.jmx").read_text(encoding="utf-8"))

    def test_failure_policies_and_teardown(self):
        testplan = self.plan.find(".//TestPlan")
        props = {p.get("name"): p.text for p in testplan.findall("boolProp")}
        self.assertEqual(props.get("TestPlan.tearDown_on_shutdown"), "true")
        groups = {g.get("testname"): g for g in self.plan.iter("ThreadGroup")}
        names = ["推送预检与校准（1用户）"] + [
            f"通知推送对账 · {n}人" for n in (10, 30, 50, 100, 200)]
        for name in names:
            prop = next(p for p in groups[name].findall("stringProp")
                        if p.get("name") == "ThreadGroup.on_sample_error")
            self.assertEqual(prop.text, "stoptest", name)
        for name, group in groups.items():
            if name.startswith("准备 ·"):
                prop = next(p for p in group.findall("stringProp")
                            if p.get("name") == "ThreadGroup.on_sample_error")
                self.assertEqual(prop.text, "stoptest", name)
        self.assertEqual(self.jmx_text.count('testname="失败保护（停止后续请求）"'),
                         len(list(self.plan.iter("ThreadGroup"))))
        self.assertGreaterEqual(self.jmx_text.count('testname="失败保护（记录中断）"'), 32)
        self.assertIn("props.put('perfAborted', 'false')", self.jmx_text)

    def test_inline_scripts_resolve_python_executable(self):
        self.assertNotIn("new ProcessBuilder('python'", self.jmx_text)
        self.assertNotIn("new ProcessBuilder(&apos;python&apos;", self.jmx_text)
        self.assertIn("pythonExec = candidates.find", self.jmx_text)

    def test_office_mixed_and_observer_wired_without_duplicate_users(self):
        groups = {g.get("testname"): g for g in self.plan.iter("ThreadGroup")}
        for n in (10, 30, 50, 100, 200):
            name = f"通知与日志 · {n}业务用户 + 1观察者"
            self.assertIn(name, groups)
            group = groups[name]
            threads = next(p.text for p in group.findall("intProp")
                           if p.get("name") == "ThreadGroup.num_threads")
            self.assertEqual(int(threads), n + 1, name)
            self.assertIn(f"ctx.getThreadNum() != {n}", self.jmx_text)
            self.assertIn(f"ctx.getThreadNum() == {n}", self.jmx_text)
        recovery = groups["通知恢复 · 10业务用户 + 1观察者（180秒）"]
        threads = next(p.text for p in recovery.findall("intProp")
                       if p.get("name") == "ThreadGroup.num_threads")
        self.assertEqual(int(threads), 11)
        self.assertEqual(self.jmx_text.count("观察者：创始人（1独立账号"), 6)
        self.assertIn('perfUid">founder</stringProp>', self.jmx_text)
        self.assertEqual(self.jmx_text.count("IfController.condition\">${notifyDue}"), 6)
        self.assertEqual(self.jmx_text.count("IfController.condition\">${journalDue}"), 6)
        self.assertIn("混合日历首读（每用户一次）", self.jmx_text)
        self.assertIn("混合日志（错峰一次）", self.jmx_text)

    def test_office_timers_use_flow_periods(self):
        start = self.jmx_text.index('testname="准备 · 通知与日志 · 10人"')
        end = self.jmx_text.index('testname="准备 · 通知标记已读（独立未读探针）"')
        section = self.jmx_text[start:end]
        delays = [line.split(">")[1].split("<")[0]
                  for line in section.splitlines() if "ConstantTimer.delay" in line]
        self.assertEqual(len(delays), 22)
        self.assertEqual(delays.count("${warmupPeriodMs}"), 5)
        self.assertEqual(delays.count("${calendarPeriodMs}"), 6)
        self.assertEqual(delays.count("${periodMs}"), 11)
        self.assertFalse(any(d.isdigit() for d in delays))

    def test_office_flow_matches_unified_group_names(self):
        self.assertIn("resolveGroupConfig", self.flow)
        self.assertIn("通知与日志", self.flow)
        self.assertIn("通知恢复", self.flow)
        self.assertIn("通知标记已读", self.flow)
        self.assertIn("founderObserver", self.flow)
        self.assertIn("groupSettings['founder-observer']", self.flow)
        self.assertIn("mixedJournalTick", self.flow)
        self.assertIn("mixedJournalDone", self.flow)
        self.assertIn("notifyDue", self.flow)
        self.assertIn("journalDue", self.flow)

    def test_index_task_fetch_sql_wired_in_unified_flow(self):
        flow = (ROOT / "performance" / "auth-tasks" / "flow.groovy").read_text(encoding="utf-8")
        self.assertIn("taskFetch", flow)
        self.assertIn("task-fetch", flow)
        self.assertIn("index-sql-replay-task-fetch", flow)
        self.assertIn("index-sql-control-task-fetch", flow)
        self.assertIn("table_io_waits_summary_by_table",
                      (ROOT / "performance" / "mysql" / "init.sh").read_text(encoding="utf-8"))

    def test_business_mixed_groups_and_prepare_args(self):
        groups = {g.get("testname"): g for g in self.plan.iter("ThreadGroup")}
        bean = (ROOT / "performance" / "gui" / "prepare-tier.bsh").read_text(encoding="utf-8")
        self.assertIn("--journal-threads", bean)
        self.assertIn("--journal-warmup-seconds", bean)
        self.assertIn("--journal-sample-seconds", bean)
        flow = (ROOT / "performance" / "business-flows" / "flow.groovy").read_text(encoding="utf-8")
        for token in ("mixedMode", "businessMixedRunStart_", "businessMixedWarmupEnd_",
                      "businessMixedFormalEnd_", "addNativeStepResult",
                      "business-step:", "business-chain:", "usedBuckets",
                      "ThreadLocalRandom", "mixedLastCreate", "businessMixedLoginGate",
                      "gatedLogin"):
            self.assertIn(token, flow)
        for n in (10, 30, 50, 100, 200):
            self.assertIn(f"准备 · 业务链混合 · {n}人", groups)
            self.assertIn(f"业务链混合 · {n}人", groups)
            prep_name = f"准备本档数据（业务链混合 · {n}人）"
            prep = next(s for s in self.plan.iter("BeanShellSampler")
                        if s.get("testname") == prep_name)
            params = prep.findtext("stringProp[@name='BeanShellSampler.parameters']") or ""
            self.assertIn(f"business {n} {n}", params)
            self.assertIn("${__P(business_warmup_seconds,60)}", params)
            self.assertIn("${__P(business_sample_seconds,600)}", params)
            warm_name = f"JTL 预热 · 业务链混合 · {n}人"
            formal_name = f"JTL 正式 · 业务链混合 · {n}人"
            for name, suffix in ((warm_name, f"business-{n}-warmup.jtl"),
                                 (formal_name, f"business-{n}-formal.jtl")):
                collector = next(c for c in self.plan.iter("ResultCollector")
                                 if c.get("testname") == name)
                self.assertIn(suffix, collector.findtext("stringProp[@name='filename']") or "")
                save = collector.find(".//value[@class='SampleSaveConfiguration']")
                self.assertEqual(save.findtext("subresults"), "true")
                self.assertEqual(save.findtext("fieldNames"), "true")
        self.assertIn("testname=\"业务链混合预热（共享窗口） · 200人\"", self.jmx_text)
        self.assertIn("businessMixedWarmupEnd_200", self.jmx_text)
        self.assertIn("businessMixedFormalEnd_200", self.jmx_text)
        self.assertIn("perfMode\">mixed", self.jmx_text)
        self.assertEqual(self.jmx_text.count('testname="失败保护（停止后续请求）"'),
                         len(list(self.plan.iter("ThreadGroup"))))


if __name__ == "__main__":
    unittest.main()
