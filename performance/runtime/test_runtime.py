import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from metrics import gc_events, os_metrics, stats, peak, resource, NA
from tables import overlap
import fixture as runtime_fixture
import load as runtime_load
import report as runtime_report


def request(start, duration, status="200", error=""):
    return dict(utc_ms=start, elapsed_ms=duration, status=status, error=error)


class RuntimeTests(unittest.TestCase):
    def test_nearest_rank_and_deduplication(self):
        samples = [request(0, n, "304") for n in range(1, 20)]
        samples += [request(0, 500, "500", "http-500")]
        result = stats(samples[::-1], 10)
        self.assertEqual((result["p95_ms"], result["rps"], result["error_pct"]), (19, 2, 5))
        self.assertEqual(result["status304"], 19)
        self.assertEqual(stats([], 1)["p95_ms"], NA)

    def test_half_open_request_intervals(self):
        data = [request(0, 3), request(3, 1), request(1, 2)]
        self.assertEqual(peak(data), 2)
        self.assertEqual(list(overlap(data, 3, 4)), [data[1]])
        self.assertEqual(peak([dict(request(1, 2.4), user="a"), dict(request(3, 2), user="a")]), 1)

    def test_pause_end_is_not_gc_start_or_concurrent_time(self):
        with TemporaryDirectory() as temp:
            path = Path(temp)
            (path/"gc.log").write_text(
                "[1970-01-01T00:00:00.003+0000][info][gc,start ] GC(7) Pause Young\n"
                "[1970-01-01T00:00:00.006+0000][info][gc       ] GC(7) Pause Young 2.500ms\n"
                "[1970-01-01T00:00:00.009+0000][info][gc       ] GC(8) Concurrent Mark 3.000ms\n")
            self.assertEqual(gc_events(path), ([(3.5, 6, 2.5, 7)], [3, 9]))

    def test_os_parsing_excludes_boot_average_and_non_target_pid(self):
        with TemporaryDirectory() as temp:
            path = Path(temp)
            (path/"pidstat.txt").write_text(
                "5 0 1 5 2 0 0 7.00 6 100 1 920000 480000 0 0 0 0 0 java\n"
                "5 0 22 5 2 0 0 92 6 100 1 920000 480000 0 0 0 0 0 java\n")
            (path/"vmstat.txt").write_text(
                "0 0 0 0 0 0 0 0 0 0 0 0 10 0 90 0 0 0 1970-01-01 00:00:00\n"
                "0 0 0 0 0 0 0 0 0 0 0 0 30 0 70 0 0 0 1970-01-01 00:00:05\n")
            self.assertEqual(os_metrics(path), ([(5000,7.0,480000)], [(5000,30)]))

    def test_short_batch_uses_cpu_boundaries_and_no_invented_rss(self):
        start = dict(utc_ms=0, kind="start", cpu_ns=100, busy=2, threads=8, recv_q=NA,
                     heap_B=90, gc_count=1, gc_ms=2, pending=0, requests=5, errors=0)
        end = dict(start, utc_ms=200, kind="end", cpu_ns=400000100, gc_count=2, gc_ms=20)
        result = resource([start,end], [], [], [(100,103,3,1)], 0, 200)
        self.assertEqual((result["points"], result["cpu_ms"], result["cpu_pct"]), (0,400,200))
        self.assertEqual((result["gc_ms"], result["longest_ms"]), (18,3))
        self.assertEqual((result["rss_KiB"], result["recv_q"]), (NA,NA))


class RuntimeFixtureAndCadenceTests(unittest.TestCase):
    def test_two_hundred_user_fixture_counts(self):
        manifest = runtime_fixture.build_manifest(200)
        self.assertEqual(manifest["user_count"], 200)
        self.assertEqual(manifest["counts"]["department"], 20)
        self.assertEqual(manifest["counts"]["team"], 40)
        self.assertEqual(manifest["counts"]["app_user"], 200)
        self.assertEqual(manifest["counts"]["task"], 12000)
        self.assertEqual(manifest["counts"]["task_user"], 12000)
        self.assertEqual(manifest["counts"]["notification"], 41040)
        self.assertEqual(manifest["counts"]["notification_user"], 41040)
        self.assertEqual(manifest["last_notification_id"], 41040)
        legacy = runtime_fixture.build_manifest(50)
        self.assertEqual(legacy["counts"]["department"], 5)
        self.assertEqual(legacy["counts"]["notification"], 10040)

    def test_duration_windows_and_cadence_for_200(self):
        windows = dict((name, (count, duration, journal))
                       for name, count, duration, journal in runtime_load.duration_windows(200))
        self.assertEqual(windows["warm"], (200, 60, 0))
        self.assertEqual(windows["mixed"], (200, 600, 200))
        self.assertEqual(windows["recovery"], (10, 180, 0))
        # 600 s mixed => 40 poll ticks, 10 notify/browse ticks, one journal write per user.
        self.assertEqual(600 // 15, 40)
        self.assertEqual(600 // 60, 10)
        calibrate = runtime_load.duration_windows(2)
        self.assertEqual([w[0] for w in calibrate], ["warm", "mixed"])
        self.assertEqual([w[2] for w in calibrate], [60, 60])
        legacy = runtime_load.duration_windows(50)
        self.assertIn(("recovery", 10, 180, 0), legacy)

    def test_report_discovers_new_tiers_without_dropping_200(self):
        with TemporaryDirectory() as temp:
            run = Path(temp)
            for name in ("2", "10", "30", "50", "100", "200"):
                tier = run / name
                tier.mkdir()
                (tier / "windows.csv").write_text("window\n", encoding="utf-8")
            self.assertEqual([p.name for p in runtime_report.tier_dirs(run)],
                             ["2", "10", "30", "50", "100", "200"])


if __name__ == "__main__":
    unittest.main()
