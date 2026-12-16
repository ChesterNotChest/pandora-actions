"""Tests for the capture-to-report pipeline, using a synthetic capture.

The capture these tests build is a hand-written fixture in a temporary directory: it
proves the aggregation, the mechanical checks and the Markdown rendering run end to
end, and that a missing or contradictory channel fails loudly. It is **not** load-test
evidence and is never published — the numbers in `performance/database.md` must come
from `bash performance/database.sh measure`.
"""
import csv
import datetime as dt
import tempfile
import unittest
from pathlib import Path

import tables
from checks import check_windows, preflight

T0 = int(dt.datetime(2025, 12, 1, tzinfo=dt.timezone.utc).timestamp() * 1000)
WINDOWS = [("login-1", T0, T0 + 2000), ("cold", T0 + 3000, T0 + 4000),
           ("stable", T0 + 4100, T0 + 4200), ("warm", T0 + 5000, T0 + 65000),
           ("mixed", T0 + 66000, T0 + 126000)]
TEXTS = {"d1": "SELECT `id` FROM `task` WHERE `department_id` = ?",
         "d2": "SELECT `id` FROM `task` JOIN `task_user` ON `task`.`id` = `task_user`.`task_id`",
         "d3": "SELECT `revision` FROM `conditional_read_revision` WHERE `scope` = ?",
         # The driver's own readback in performance/runtime/load.py: same table, no
         # bound parameter. It must never appear in the report.
         "d9": "SELECT `scope` , `revision` FROM `conditional_read_revision` "
               "ORDER BY `scope`",
         "d4": "INSERT INTO `journal` (`content`) VALUES (?)"}
TICKS = list(range(T0, T0 + 126001, 5000))


def write(path, header, records):
    with path.open("w", encoding="utf-8", newline="") as out:
        writer = csv.writer(out, lineterminator="\n")
        writer.writerow(header.split())
        writer.writerows(records)


def build(folder, vu=2):
    folder.mkdir(parents=True, exist_ok=True)
    write(folder / "windows.csv",
          "window vu start end authorization notifications tasks task_fetch notification_fetch",
          [[name, vu, start, end, 0, 1 if name == "mixed" else 0, 0, 0, 0]
           for name, start, end in WINDOWS])
    markers, statements, samples, transactions = [], [], [], []
    sequence = 0
    for name, start, end in WINDOWS:
        for edge, moment in (("start", start), ("end", end)):
            for _ in range(2):
                sequence += 1
                markers.append([name, edge, sequence, moment, moment + 1, 7,
                                100 + sequence, moment * 10**9,
                                (moment + 1) * 10**9, 10**9])
        for offset, digest in ((100, "d1"), (400, "d2"), (900, "d3")):
            statements.append([11, sequence * 10 + offset, digest, "runtime_test",
                               "runtime_test", (start + offset) * 10**9,
                               (start + offset + 5) * 10**9, 5 * 10**9, 0, 12, 1, 0,
                               0, 0, 0, "", ""])
        statements.append([11, sequence * 10 + 1, "d4", "runtime_test", "runtime_test",
                           (start + 100) * 10**9, (start + 109) * 10**9, 9 * 10**9,
                           0, 3, 0, 1, 0, 0, 0, 900 + sequence, "TRANSACTION"])
        transactions.append([11, 900 + sequence, 905 + sequence, "COMMITTED",
                             4242 + sequence, "", "YES", "REPEATABLE READ", "READ WRITE",
                             9 * 10**9, "", ""])
        for step in range(0, (end - start) // 500 + 1):
            samples.append([name, start + step * 500, 12, "login", "employee", 1, 20,
                            "/tasks", "", "ordinary", 200, ""])
    write(folder / "markers.csv",
          "window edge seq t0_ms t1_ms thread_id event_id timer_start timer_end timer_wait",
          markers)
    write(folder / "statements.csv",
          "thread_id event_id digest object_schema current_schema timer_start timer_end "
          "timer_wait lock_time rows_examined rows_sent rows_affected no_index_used "
          "created_tmp_tables created_tmp_disk_tables nesting_event_id nesting_event_type",
          statements)
    write(folder / "transactions.csv",
          "thread_id event_id end_event_id state trx_id gtid autocommit isolation_level "
          "access_mode timer_wait nesting_event_id nesting_event_type", transactions)
    write(folder / "samples.csv",
          "window utc_ms elapsed_ms label role user bucket path page mode status error",
          samples)
    write(folder / "sample.csv",
          "tick utc_ms mysql_utc_ms lock_waits deadlock_total threads_connected "
          "threads_running queries history_statements history_transactions",
          [[index + 1, moment, moment, 1 if index % 7 == 0 else 0, 0, 6, 2, 100, 40, 5]
           for index, moment in enumerate(TICKS)])
    write(folder / "locks.csv",
          "tick utc_ms requesting_thread_id requesting_event_id blocking_thread_id "
          "blocking_event_id engine requesting_transaction_id blocking_transaction_id",
          [[7, T0 + 30000, 11, 120, 12, 118, "INNODB", 4242, 4240]])
    write(folder / "mysql.csv",
          "tick utc_ms digest digest_text count_star sum_timer_wait sum_lock_time "
          "sum_rows_examined sum_rows_sent",
          [[index + 1, moment, digest, text, (index + 1) * 4, (index + 1) * 4 * 10**9,
            0, (index + 1) * 12, (index + 1) * 4]
           for index, moment in enumerate(TICKS) for digest, text in TEXTS.items()])
    write(folder / "pool.csv",
          "tick utc_ms pool active idle pending max acquire_count acquire_seconds timeout_count",
          [[index + 1, moment, "pandora-prod-pool", 4.0, 2.0, 0.0 if index % 9 else 1.0,
            30.0, index * 5.0, index * 0.05, 0.0]
           for index, moment in enumerate(TICKS)])
    lines = ["mysql version=8.4.11 performance_schema=1 max_connections=151 "
             "statements_history_long_size=50000 transactions_history_long_size=50000 "
             "max_sql_text_length=1024 max_digest_length=1024 max_digest_sample_age=60 "
             "wait_timeout=28800 transaction_isolation=REPEATABLE-READ"]
    lines += [f"consumer {name} YES" for name in
              ("events_statements_current", "statements_digest",
               "events_statements_history_long", "events_transactions_current",
               "events_transactions_history_long")]
    lines.append("instrument enabled=YES timed=YES count=180")
    lines.append("grant GRANT SELECT ON `performance_schema`.* TO `collector`@`%`")
    lines.append("grant GRANT PROCESS ON *.* TO `collector`@`%`")
    lines += [f"pool {metric} pool=pandora-prod-pool baseUnit=seconds {body}"
              for metric, body in (("active", "VALUE=4.0"), ("idle", "VALUE=2.0"),
                                   ("pending", "VALUE=0.0"), ("max", "VALUE=30.0"),
                                   ("acquire", "COUNT=600.0 TOTAL_TIME=3.0"),
                                   ("timeout", "COUNT=0.0"))]
    lines.append("collector sampler_thread=40 tick_seconds=5")
    (folder / "preflight.txt").write_text("\n".join(lines) + "\n", encoding="utf-8",
                                          newline="\n")
    (folder / "profile.txt").write_text("maximum-pool-size=30 minimum-idle=5 "
                                        "connection-timeout=5000 "
                                        "pool-name=pandora-prod-pool\n",
                                        encoding="utf-8", newline="\n")
    (folder / "cmdline.txt").write_text(
        "java --spring.profiles.active=prod --server.address=127.0.0.1 "
        "--management.server.address=127.0.0.1 "
        "--management.endpoints.web.exposure.include=health,info,metrics\n",
        encoding="utf-8", newline="\n")
    (folder / "network.txt").write_text(
        "port management 9280\nport server 8080\n0100007F:2440 0A\n0100007F:1F90 0A\n",
        encoding="utf-8", newline="\n")
    (folder / "affiliation.txt").write_text('{"ready": true, "issues": []}\n',
                                            encoding="utf-8", newline="\n")
    (folder / "baseline.txt").write_text("app_user 50\n", encoding="utf-8", newline="\n")
    (folder / "explain.txt").write_text("digest d1 class task-list calls 40\n",
                                        encoding="utf-8", newline="\n")
    # Real `iostat -dx -t 5` layout: stamp, Device header, rows; the first report is
    # the since-boot average and every later report is a 5 s interval.
    io = ["Linux 6.6.87.2-microsoft-standard-WSL2 (host)\t12/01/25\t_x86_64_\t(12 CPU)",
          "", "12/01/25 00:00:00",
          "Device  r/s  rkB/s  r_await  w/s  wkB/s  w_await  %util",
          "vda     999  999    9.0      999  999    9.0      99.0", "", ""]
    for index, moment in enumerate(TICKS):
        stamp = dt.datetime.fromtimestamp(moment / 1000, dt.timezone.utc).strftime(
            "%m/%d/%y %H:%M:%S")
        io += [stamp, "Device  r/s  rkB/s  r_await  w/s  wkB/s  w_await  %util",
               f"vda     {10 + index}  {100 + index}  1.5  {20 + index}  "
               f"{200 + index}  2.5  30.0"]
    (folder / "iostat.txt").write_text("\n".join(io) + "\n", encoding="utf-8",
                                       newline="\n")
    return folder


class TierDiscovery(unittest.TestCase):
    def test_captures_discover_new_100_200_tiers(self):
        import report as mysql_report
        with tempfile.TemporaryDirectory() as temp:
            run = Path(temp) / "run"
            run.mkdir()
            for name in ("2", "10", "30", "50", "100", "200"):
                tier = run / name
                tier.mkdir()
                (tier / "windows.csv").write_text("window\n", encoding="utf-8")
            found = mysql_report.captures_of([run])
            self.assertEqual([p.name for p in found],
                             ["2", "10", "30", "50", "100", "200"])


class Pipeline(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="database-pipeline-"))
        self.runs = []
        for name in ("20261214t000001z", "20261214t000002z"):
            run = self.root / name
            run.mkdir(parents=True)
            (run / "version.txt").write_text("0" * 40 + "\n", encoding="utf-8",
                                             newline="\n")
            (run / "service.txt").write_text(
                "service_jar_name=server-1.0.0.jar\n"
                "service_jar_sha256=" + "a" * 64 + "\n"
                "service_source_tree=" + "b" * 40 + "\n",
                encoding="utf-8", newline="\n")
            for vu in (2, 10, 30, 50):
                build(run / str(vu), vu)
            self.runs.append(run)
        self.captures = [self.runs[0] / "2"] + [self.runs[1] / str(vu)
                                                for vu in (10, 30, 50)]

    def test_checks_and_render_cover_every_required_section(self):
        for folder in self.captures:
            preflight(folder)
            check_windows(folder, "mysql")
            check_windows(folder, "pool")
        tables.render(self.root, self.captures)
        document = (self.root / "database.md").read_text(encoding="utf-8")
        for heading in ("# MySQL 与连接池只读采集", "## mysql", "### 按请求标签",
                        "### 按 SQL digest", "#### 稳定命中组的列表 SQL",
                        "### 日志写入事务", "### 窗口锚定与采集缺口", "### 锁等待与异常",
                        "### 执行计划", "## pool", "### 主机磁盘 I/O", "### 采集单位与交接"):
            self.assertIn(heading, document)
        for column in ("运行", "实例", "平均 ms", "接口 P95 ms", "SQL 次数",
                       "锁采样点", "有等待点", "死锁 Δ", "扫描行", "标签", "角色"):
            self.assertIn(column, document)
        self.assertIn("漏采与零等待不混为一谈", document)
        # The driver's own readback must be gone from every view of the evidence.
        self.assertNotIn("ORDER BY `scope`", document)
        self.assertNotIn("|d9|", document)

    def test_unready_affiliation_blocks_the_tier(self):
        (self.captures[0] / "affiliation.txt").write_text(
            '{"ready": false, "issues": []}\n', encoding="utf-8", newline="\n")
        with self.assertRaises(ValueError) as caught:
            preflight(self.captures[0])
        self.assertIn("ready", str(caught.exception))

    def test_public_listener_blocks_the_tier(self):
        (self.captures[0] / "network.txt").write_text(
            "port management 9280\nport server 8080\n0100007F:2440 0A\n00000000:1F90 0A\n",
            encoding="utf-8", newline="\n")
        with self.assertRaises(ValueError) as caught:
            preflight(self.captures[0])
        self.assertIn("仅回环", str(caught.exception))

    def test_declared_and_observed_pool_limit_must_agree(self):
        path = self.captures[0] / "profile.txt"
        path.write_text(path.read_text(encoding="utf-8").replace("maximum-pool-size=30",
                                                                "maximum-pool-size=20"),
                        encoding="utf-8", newline="\n")
        with self.assertRaises(ValueError) as caught:
            preflight(self.captures[0])
        self.assertIn("池上限不一致", str(caught.exception))


if __name__ == "__main__":
    unittest.main()
