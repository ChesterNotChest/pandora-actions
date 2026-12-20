"""Unit tests for the arithmetic and parsing that the checks depend on.

These use tiny synthetic CSV files written to a temporary directory. They are inputs
to pure functions, not measurement evidence: nothing here is published, and no test
claims a load-test result. The checks that need a real run are the three mechanical
commands in test-plan.md.
"""
import csv
import datetime as dt
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from database import (NA, Anchor, anchor, classify, excluded_digest, marker_pairs,  # noqa: E402
                      p95, ps_to_ms)
from checks import LOOPBACK, port_listeners  # noqa: E402
from report import network_baseline  # noqa: E402
from tables import (active_ratio, digest_delta, iostat_samples, request_stats,  # noqa: E402
                    slowest_digests, sustained_pending, tick_bracket, transaction_window,
                    window_disk)

MARKER_HEADER = ("window edge seq t0_ms t1_ms thread_id event_id timer_start "
                 "timer_end timer_wait").split()


def folder():
    return Path(tempfile.mkdtemp(prefix="database-unit-"))


def write(target, name, header, records):
    with (target / name).open("w", encoding="utf-8", newline="") as out:
        writer = csv.writer(out, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(records)


class Percentile(unittest.TestCase):
    def test_ceiling_rule_takes_the_upper_raw_sample(self):
        self.assertEqual(p95([float(n) for n in range(1, 11)]), 10)
        self.assertEqual(p95([4.0, 1.0, 3.0, 2.0]), 4.0)

    def test_no_samples_is_na_not_zero(self):
        self.assertEqual(p95([]), NA)

    def test_picoseconds_convert_to_milliseconds(self):
        self.assertEqual(ps_to_ms(1_500_000_000), 1.5)
        self.assertEqual(ps_to_ms(NA), NA)


class Classification(unittest.TestCase):
    def test_classes_cover_the_separations_the_design_asks_for(self):
        self.assertEqual(classify("SELECT `scope` , `revision` FROM `conditional_read_revision`"),
                         "revision-select")
        self.assertEqual(classify("UPDATE `conditional_read_revision` SET `revision` = ?"),
                         "revision-update")
        self.assertEqual(classify("SELECT * FROM `app_user` WHERE `username` = ?"), "auth")
        self.assertEqual(classify("SELECT * FROM `notification` WHERE `id` = ?"), "notification")
        self.assertEqual(classify("INSERT INTO `journal` (`content`) VALUES (?)"), "journal-write")
        self.assertEqual(classify("SELECT * FROM `task` JOIN `task_user` ON ? = ?"), "task-linked")
        self.assertEqual(classify("SELECT * FROM `task` WHERE `id` = ?"), "task-list")
        self.assertEqual(classify("SELECT ?"), "other")


class HarnessFilter(unittest.TestCase):
    def test_marker_and_validation_shapes_are_excluded(self):
        self.assertTrue(excluded_digest("SELECT ?"))

    def test_driver_readback_is_excluded(self):
        self.assertTrue(excluded_digest(
            "SELECT `scope` , `revision` FROM `conditional_read_revision` "
            "ORDER BY `scope`"))

    def test_harness_reads_of_performance_schema_are_excluded(self):
        # The driver runs with runtime_test as its default schema, so the per-schema
        # filter alone would keep its own readback. The sampler's reads need no rule:
        # it connects without a default schema, so its rows have no schema to match.
        self.assertTrue(excluded_digest(
            "SELECT `object_name` , `count_fetch` FROM `performance_schema` . "
            "`table_io_waits_summary_by_table` WHERE `object_schema` = ?"))

    def test_application_revision_select_is_kept(self):
        # Over-exclusion here would delete real workload without any error.
        self.assertFalse(excluded_digest(
            "SELECT `revision` FROM `conditional_read_revision` WHERE `scope` = ?"))
        self.assertFalse(excluded_digest(
            "SELECT `id` FROM `task` WHERE `department_id` = ?"))


class Anchoring(unittest.TestCase):
    def test_offset_is_derived_from_both_timer_ends(self):
        target = folder()
        # Marker started at UTC 1000 ms with TIMER_START 100 s (in picoseconds) and
        # ended at 1010 ms with TIMER_END 110 s, so both ends give the same offset.
        write(target, "markers.csv", MARKER_HEADER, [
            ["w", "start", 1, 1000, 1010, 7, 11, 100_000_000_000,
             110_000_000_000, 10_000_000_000],
            ["w", "start", 2, 2000, 2010, 7, 13, 1_100_000_000_000,
             1_110_000_000_000, 10_000_000_000],
        ])
        found, reason = anchor(marker_pairs(target), "w", "start")
        self.assertIsNone(reason)
        self.assertEqual(found.to_ms(100_000_000_000), 1000)
        self.assertEqual(found.drift_ms, 0)

    def test_missing_marker_is_reported_not_guessed(self):
        target = folder()
        write(target, "markers.csv", MARKER_HEADER, [])
        found, reason = anchor(marker_pairs(target), "w", "start")
        self.assertIsNone(found)
        self.assertIn("标记", reason)

    def test_untimed_marker_is_reported(self):
        target = folder()
        write(target, "markers.csv", MARKER_HEADER,
              [["w", "start", 1, 1000, 1010, 7, "", "", "", ""]])
        found, reason = anchor(marker_pairs(target), "w", "start")
        self.assertIsNone(found)
        self.assertIn("计时", reason)

    def test_repeat_disagreement_becomes_drift(self):
        drift = Anchor(0, 250_000_000, 2).drift_ms
        self.assertEqual(drift, 0.25)


class Digests(unittest.TestCase):
    def test_window_difference_of_cumulative_counters(self):
        target = folder()
        header = ("tick utc_ms digest digest_text count_star sum_timer_wait "
                  "sum_lock_time sum_rows_examined sum_rows_sent").split()
        write(target, "mysql.csv", header, [
            [1, 0, "a", "SELECT `x` FROM `task`", 10, 100, 0, 50, 5],
            [2, 1000, "a", "SELECT `x` FROM `task`", 14, 140, 0, 70, 7],
        ])
        from tables import digest_series
        series = digest_series(target)
        delta = digest_delta(series, 0, 1000)
        self.assertEqual(delta["a"]["calls"], 4)
        self.assertEqual(delta["a"]["rows_examined"], 20)

    def test_counter_reset_is_na(self):
        target = folder()
        header = ("tick utc_ms digest digest_text count_star sum_timer_wait "
                  "sum_lock_time sum_rows_examined sum_rows_sent").split()
        write(target, "mysql.csv", header, [
            [1, 0, "a", "SELECT `x` FROM `task`", 10, 100, 0, 50, 5],
            [2, 1000, "a", "SELECT `x` FROM `task`", 2, 20, 0, 10, 1],
        ])
        from tables import digest_series
        self.assertIsNone(digest_delta(digest_series(target), 0, 1000)["a"])

    def test_window_without_two_snapshots_is_na(self):
        values = [(1000, "a", 1, 1, 1, 1)]
        self.assertIsNone(tick_bracket(values, 999))
        self.assertEqual(tick_bracket(values, 1000)[0], 1000)


class Requests(unittest.TestCase):
    def test_lawful_304_counts_as_success(self):
        group = [
            dict(elapsed_ms="10", status="200", error=""),
            dict(elapsed_ms="30", status="304", error=""),
            dict(elapsed_ms="20", status="500", error="http-500"),
        ]
        stats = request_stats(group, 3)
        self.assertEqual((stats["requests"], stats["ok200"], stats["status304"]), (3, 1, 1))
        self.assertEqual(stats["p95_ms"], 30)
        self.assertEqual(stats["avg_ms"], 20.0)
        self.assertEqual(stats["error_pct"], 33.333)

    def test_counter_reset_is_listed_not_swallowed(self):
        target = folder()
        header = ("tick utc_ms digest digest_text count_star sum_timer_wait "
                  "sum_lock_time sum_rows_examined sum_rows_sent").split()
        write(target, "mysql.csv", header, [
            [1, 0, "a", "SELECT `x` FROM `task`", 10, 100, 0, 50, 5],
            [2, 1000, "a", "SELECT `x` FROM `task`", 3, 30, 0, 15, 1],
        ])
        from tables import counter_resets, digest_series
        resets = counter_resets(digest_series(target), 0, 1000)
        self.assertEqual(len(resets), 1)
        self.assertEqual(resets[0][0], "a")


class Explain(unittest.TestCase):
    def test_seed_and_non_dml_digests_are_not_ranked(self):
        target = folder()
        write(target, "windows.csv",
              ("window vu start end authorization notifications tasks task_fetch "
               "notification_fetch").split(),
              [["warm", 2, 0, 1000, 0, 0, 0, 0, 0],
               ["mixed", 2, 1000, 2000, 0, 0, 0, 0, 0]])
        write(target, "mysql.csv",
              ("tick utc_ms digest digest_text count_star sum_timer_wait sum_lock_time "
               "sum_rows_examined sum_rows_sent").split(),
              [[1, 0, "seed", "INSERT INTO `notification` (`id`) VALUES (?)", 7000,
                7 * 10**12, 0, 7000, 0],
               [1, 0, "commit", "COMMIT", 900, 9 * 10**11, 0, 0, 0],
               [2, 1000, "seed", "INSERT INTO `notification` (`id`) VALUES (?)", 7000,
                7 * 10**12, 0, 7000, 0],
               [2, 1000, "commit", "COMMIT", 900, 9 * 10**11, 0, 0, 0],
               [2, 1000, "task", "SELECT `id` FROM `task` WHERE `id` = ?", 10, 10**9, 0, 10, 1],
               [3, 2000, "seed", "INSERT INTO `notification` (`id`) VALUES (?)", 7000,
                7 * 10**12, 0, 7000, 0],
               [3, 2000, "commit", "COMMIT", 1800, 18 * 10**11, 0, 0, 0],
               [3, 2000, "task", "SELECT `id` FROM `task` WHERE `id` = ?", 40, 4 * 10**11, 0,
                40, 4]])
        ranked = slowest_digests(target)
        self.assertEqual([item[2] for item in ranked], ["task"])
        self.assertEqual(ranked[0][1], 30)


class Pool(unittest.TestCase):
    def test_three_consecutive_ticks_are_a_sustained_wait(self):
        rows = [dict(pending=str(value)) for value in [0, 1, 1, 0, 1, 1, 1, 1]]
        self.assertEqual(sustained_pending(rows), 4)
        self.assertEqual(sustained_pending([dict(pending="0")]), 0)

    def test_active_ratio_is_taken_from_one_tick(self):
        rows = [dict(active="9.0", max="10.0"), dict(active="15.0", max="30.0")]
        self.assertEqual(active_ratio(rows), 0.9)
        self.assertEqual(active_ratio([dict(active="1.0", max="")]), NA)


class Transactions(unittest.TestCase):
    STATEMENTS = ("thread_id event_id digest object_schema current_schema timer_start "
                  "timer_end timer_wait lock_time rows_examined rows_sent rows_affected "
                  "no_index_used created_tmp_tables created_tmp_disk_tables "
                  "nesting_event_id nesting_event_type").split()
    TRANSACTIONS = ("thread_id event_id end_event_id state trx_id gtid autocommit "
                    "isolation_level access_mode timer_wait nesting_event_id "
                    "nesting_event_type").split()

    class Mapper:
        def to_ms(self, value):
            return value // 10**6

    def test_range_links_a_statement_without_nesting_fields(self):
        target = folder()
        write(target, "transactions.csv", self.TRANSACTIONS,
              [[7, 100, 200, "COMMITTED", 1, "", "YES", "REPEATABLE READ",
                "READ WRITE", 5 * 10**9, "", ""]])
        write(target, "statements.csv", self.STATEMENTS,
              [[7, 150, "d1", "runtime_test", "runtime_test", 0, 10**9, 10**9, 0, 1, 1, 0,
                0, 0, 0, "", ""]])
        found, missing = transaction_window(
            target, self.Mapper(), 0, 1000, set(),
            {"d1": "INSERT INTO `journal` (`content`) VALUES (?)"})
        self.assertEqual(missing, [])
        self.assertEqual(len(found), 1)
        self.assertTrue(found[0]["journal"])

    def test_unlinked_transaction_statement_is_missing_not_zero(self):
        target = folder()
        write(target, "transactions.csv", self.TRANSACTIONS, [])
        write(target, "statements.csv", self.STATEMENTS,
              [[7, 150, "d1", "runtime_test", "runtime_test", 0, 10**9, 10**9, 0, 1, 1, 0,
                0, 0, 0, 999, "TRANSACTION"]])
        found, missing = transaction_window(
            target, self.Mapper(), 0, 1000, set(),
            {"d1": "INSERT INTO `journal` (`content`) VALUES (?)"})
        self.assertEqual(found, [])
        self.assertEqual(len(missing), 1)


class NetworkBaseline(unittest.TestCase):
    def test_random_mysql_x_listener_is_not_part_of_the_checked_baseline(self):
        first = "\n".join([
            "port management 9280", "port server 8080",
            "0100007F:2440 0A", "0100007F:1F90 0A", "00000000000000000000000000000000:8124 0A"])
        second = "\n".join([
            "port management 9280", "port server 8080",
            "0100007F:2440 0A", "0100007F:1F90 0A", "00000000000000000000000000000000:9C40 0A"])
        self.assertEqual(network_baseline(first), network_baseline(second))
        self.assertNotIn("33060", " ".join(network_baseline(first)))


class Iostat(unittest.TestCase):
    # Real `iostat -dx -t 1 2` layout (sysstat 12.5.2): each report starts with a
    # `MM/DD/YY HH:MM:SS` stamp on its own line, followed by the Device header and one
    # row per device. The first report is the since-boot average and must be dropped.
    TEXT = "\n".join([
        "Linux 6.6.87.2-microsoft-standard-WSL2 (host)\t12/01/25\t_x86_64_\t(12 CPU)",
        "",
        "12/01/25 00:00:00",
        "Device            r/s     rkB/s   r_await  w/s     wkB/s   w_await  %util",
        "vda               999.0   999.0   9.0      999.0   999.0   9.0      99.0",
        "",
        "",
        "12/01/25 00:05:00",
        "Device            r/s     rkB/s   r_await  w/s     wkB/s   w_await  %util",
        "vda               10.0    100.0   1.5      20.0    200.0   2.5      30.0",
        "vdb               5.0     50.0    0.5      10.0    100.0   1.5      20.0",
        "",
        "",
        "12/01/25 00:05:05",
        "Device            r/s     rkB/s   r_await  w/s     wkB/s   w_await  %util",
        "vda               20.0    200.0   2.5      40.0    400.0   3.5      40.0",
        "vdb               10.0    100.0   1.5      20.0    200.0   2.5      30.0",
    ])

    def test_since_boot_block_is_dropped_and_rates_sum_across_devices(self):
        target = folder()
        (target / "iostat.txt").write_text(self.TEXT, encoding="utf-8", newline="\n")
        base = int(dt.datetime(2025, 12, 1, 0, 5, 0, tzinfo=dt.timezone.utc).timestamp() * 1000)
        samples, reason = iostat_samples(target, base)
        self.assertIsNone(reason)
        self.assertEqual(samples[0][0], base)
        self.assertEqual(len(samples), 4)
        found, why = window_disk(samples, base, base + 5000)
        self.assertIsNone(why)
        self.assertEqual(found["disk_ticks"], 2)
        self.assertEqual(found["disk_devices"], 2)
        # 15 r/s at 00:05:00 and 30 r/s at 00:05:05, summed per device then averaged.
        self.assertEqual(found["read_per_s"], 22.5)
        self.assertEqual(found["util_pct"], 40.0)
        self.assertEqual(found["w_await_ms"], 3.5)

    def test_report_date_wins_over_the_run_date(self):
        target = folder()
        (target / "iostat.txt").write_text(self.TEXT, encoding="utf-8", newline="\n")
        base = int(dt.datetime(2025, 12, 2, 1, 0, 0, tzinfo=dt.timezone.utc).timestamp() * 1000)
        samples, reason = iostat_samples(target, base)
        self.assertIsNone(reason)
        self.assertEqual(samples[0][0],
                         int(dt.datetime(2025, 12, 1, 0, 5, 0,
                                         tzinfo=dt.timezone.utc).timestamp() * 1000))


class Listeners(unittest.TestCase):
    # Already reduced to `local_address st` by the capture command.
    TEXT = "\n".join([
        "local_address st",
        "0100007F:2440 0A",
        "00000000:01F4 0A",
        "0100007F:0CEA 01",
    ])

    def test_only_listening_sockets_are_reported(self):
        found = port_listeners(self.TEXT)
        self.assertIn((0x2440, "0100007F"), found)      # 9280 on loopback
        self.assertIn((0x01F4, "00000000"), found)      # 500 on every address
        self.assertEqual(len(found), 2)                 # the ESTABLISHED row is skipped

    def test_any_address_is_not_loopback(self):
        self.assertIn("0100007F", LOOPBACK)
        self.assertIn("0000000000000000FFFF00000100007F", LOOPBACK)
        self.assertNotIn("00000000", LOOPBACK)
        self.assertIn("00000000000000000000000001000000", LOOPBACK)


if __name__ == "__main__":
    unittest.main()
