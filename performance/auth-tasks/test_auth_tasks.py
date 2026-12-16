import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fixture


class AuthTasksFixtureTests(unittest.TestCase):
    def setUp(self):
        self.manifest = fixture.build_manifest()
        self.accounts = self.manifest["accounts"]

    def test_accounts_and_roles(self):
        self.assertEqual(len(self.accounts), 50)
        heads = [uid for uid, acc in self.accounts.items() if acc["role"] == "head"]
        self.assertEqual(heads, ["1", "11", "21", "31", "41"])
        self.assertEqual(self.accounts["1"]["bucket"], 0)
        self.assertEqual(self.accounts["2"]["bucket"], 1)
        self.assertEqual(self.accounts["3"]["bucket"], 2)

    def test_task_totals_and_ordering(self):
        for uid in range(1, 51):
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

    def test_filter_ids_are_perfmatch(self):
        acc = self.accounts["2"]
        self.assertEqual(acc["filter_ids"], list(range(61 + 30, 61 + 60)))
        self.assertTrue(all(t == tid for t, tid in zip(acc["filter_ids"], range(91, 121))))

    def test_calendar_range_is_business_month_utc(self):
        start = self.manifest["month_start"]
        end = self.manifest["month_end"]
        self.assertTrue(start.endswith("Z") and end.endswith("Z"))
        self.assertLess(start, end)


if __name__ == "__main__":
    unittest.main()
