import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fixture
import report


class AuthTasksFixtureTests(unittest.TestCase):
    def setUp(self):
        self.manifest = fixture.build_manifest()
        self.accounts = self.manifest["accounts"]

    def test_accounts_and_roles(self):
        self.assertEqual(len(self.accounts), 200)
        self.assertEqual(self.manifest["counts"]["department"], 20)
        self.assertEqual(self.manifest["counts"]["team"], 40)
        self.assertEqual(self.manifest["counts"]["app_user"], 200)
        self.assertEqual(self.manifest["counts"]["task"], 12000)
        self.assertEqual(self.manifest["counts"]["notification"], 41040)
        heads = [uid for uid, acc in self.accounts.items() if acc["role"] == "head"]
        self.assertEqual(heads, [str(uid) for uid in range(1, 201, 10)])
        self.assertEqual(self.accounts["1"]["bucket"], 0)
        self.assertEqual(self.accounts["2"]["bucket"], 1)
        self.assertEqual(self.accounts["3"]["bucket"], 2)
        self.assertEqual(self.accounts["200"]["department"], 20)

    def test_task_totals_and_ordering(self):
        for uid in range(1, 201):
            acc = self.accounts[str(uid)]
            expected_default = 600 if acc["role"] == "head" else 60
            self.assertEqual(len(acc["default_ids"]), expected_default)
            self.assertEqual(len(set(acc["default_ids"])), expected_default)
            self.assertEqual(len(acc["filter_ids"]), 30)
            self.assertEqual(len(acc["deep_ids"]), 20)
            self.assertEqual(acc["deep_page"], 29 if acc["role"] == "head" else 2)
            self.assertEqual(acc["deep_ids"],
                             acc["default_ids"][acc["deep_page"] * 20:(acc["deep_page"] + 1) * 20])
            self.assertEqual(len(acc["calendar_ids"]), 24)
            base = 60 * (uid - 1)
            self.assertEqual(acc["calendar_ids"], list(range(base + 1, base + 25)))
            self.assertEqual(acc["calendar_task_id"], base + 1)

    def test_legacy_fifty_user_manifest_is_supported(self):
        legacy = fixture.build_manifest(50)
        self.assertEqual(len(legacy["accounts"]), 50)
        self.assertEqual(legacy["counts"]["department"], 5)
        self.assertEqual(legacy["counts"]["notification"], 10040)
        self.assertEqual(legacy["last_notification_id"], 10040)

    def test_head_visible_set_is_department_only(self):
        head = self.accounts["1"]
        self.assertEqual(len(head["default_ids"]), 600)
        self.assertTrue(all(1 <= tid <= 600 for tid in head["default_ids"]))
        self.assertFalse(any(tid > 600 for tid in head["default_ids"]))
        # Today's 24 tasks for each of the 10 department accounts sort before the later set.
        today = [tid for tid in head["default_ids"] if (tid - 1) % 60 < 24]
        later = [tid for tid in head["default_ids"] if (tid - 1) % 60 >= 24]
        self.assertEqual(len(today), 240)
        self.assertEqual(head["default_ids"], today + later)
        last_head = self.accounts["191"]
        self.assertEqual(last_head["role"], "head")
        self.assertEqual(last_head["department"], 20)
        self.assertTrue(all(11401 <= tid <= 12000 for tid in last_head["default_ids"]))

    def test_filter_ids_are_perfmatch(self):
        acc = self.accounts["2"]
        self.assertEqual(acc["filter_ids"], list(range(61 + 30, 61 + 60)))
        self.assertTrue(all(t == tid for t, tid in zip(acc["filter_ids"], range(91, 121))))

    def test_calendar_range_is_business_month_utc(self):
        start = self.manifest["month_start"]
        end = self.manifest["month_end"]
        self.assertTrue(start.endswith("Z") and end.endswith("Z"))
        self.assertLess(start, end)


class ReportMetricTests(unittest.TestCase):
    def test_short_batch_rps_uses_real_start_to_end_not_completion_span(self):
        # Both rows use finish time in utc_ms; the first request began 10 ms earlier.
        rows = [
            dict(utc_ms="1010", elapsed_ms="10", error=""),
            dict(utc_ms="1008", elapsed_ms="3", error=""),
        ]
        self.assertAlmostEqual(report.actual_seconds(rows), 0.01)
        result = report.stats([10.0, 3.0], report.actual_seconds(rows), 1)
        self.assertEqual(result["error_pct"], 50.0)
        self.assertEqual(result["rps"], 200.0)

    def test_report_error_rate_is_real_failure_count(self):
        result = report.stats([5.0, 7.0], 1.0, 1)
        self.assertEqual(result["error_pct"], 50.0)


if __name__ == "__main__":
    unittest.main()
