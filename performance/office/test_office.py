import importlib.util
import sys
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
