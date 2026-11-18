import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from report_coverage import jacoco, lcov


class CoverageTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / 'report'

    def parse(self, content, reader):
        self.path.write_text(content, encoding='utf-8')
        return reader(self.path)

    def test_jacoco_uses_root_totals_only(self):
        result = self.parse('<report><package><counter type="LINE" covered="999" missed="0"/></package><counter type="LINE" covered="3" missed="1"/><counter type="BRANCH" covered="1" missed="1"/></report>', jacoco)
        self.assertEqual(result['line'], {'covered': 3, 'total': 4, 'percent': 75.0})
        self.assertEqual(result['branch']['percent'], 50)

    def test_missing_branches_are_absent(self):
        result = self.parse('<report><counter type="LINE" covered="1" missed="0"/><counter type="BRANCH" covered="0" missed="0"/></report>', jacoco)
        self.assertIsNone(result['branch'])

    def test_invalid_xml_counters(self):
        for content in ['<report/>', '<report><counter type="LINE" covered="0" missed="0"/></report>', '<report><counter type="LINE" covered="-1" missed="2"/></report>']:
            with self.subTest(content=content), self.assertRaises(ValueError):
                self.parse(content, jacoco)

    def test_lcov_merges_repeated_sources(self):
        result = self.parse('SF:lib/business.dart\nDA:1,0\nDA:2,2\nBRDA:1,0,0,-\nend_of_record\nSF:lib/business.dart\nDA:1,1\nBRDA:1,0,0,1\nBRDA:1,0,1,0\nend_of_record\n', lcov)
        self.assertEqual(result['line']['total'], 2)
        self.assertEqual(result['line']['percent'], 100)
        self.assertEqual(result['branch']['percent'], 50)

    def test_generated_exclusion_does_not_hide_business(self):
        result = self.parse('SF:lib/core/api/generated/client.dart\nDA:1,0\nend_of_record\nSF:lib/model.g.dart\nDA:1,0\nend_of_record\nSF:lib/domain/model.dart\nDA:1,0\nDA:2,1\nend_of_record\n', lcov)
        self.assertEqual(result['line']['percent'], 50)
        self.assertIsNone(result['branch'])

    def test_missing_report(self):
        with self.assertRaises(OSError):
            lcov(self.path)

    def test_invalid_lcov(self):
        for content in ['', 'SF:lib/a.dart\nDA:1,1', 'DA:1,1\nend_of_record', 'SF:lib/a.dart\nDA:1,-2\nend_of_record']:
            with self.subTest(content=content), self.assertRaises(ValueError):
                self.parse(content, lcov)

    def test_report_only_cli_and_invalid_input_failure(self):
        self.path.write_text('SF:lib/business.dart\nDA:1,0\nend_of_record', encoding='utf-8')
        output = Path(self.temp.name) / 'out.json'
        script = Path(__file__).resolve().parents[1] / 'report_coverage.py'
        args = [sys.executable, str(script), '--lcov', str(self.path), '--output', str(output)]
        result = subprocess.run(args, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(output.read_text())['frontend']['line']['percent'], 0)
        self.path.write_text('invalid', encoding='utf-8')
        self.assertNotEqual(subprocess.run(args, capture_output=True).returncode, 0)

    def test_baseline_below_does_not_fail_or_hide_the_delta(self):
        self.path.write_text('SF:lib/business.dart\nDA:1,0\nend_of_record', encoding='utf-8')
        baseline = Path(self.temp.name) / 'baseline.json'
        baseline.write_text(json.dumps({
            'coverage': {'frontend': {'line': {'percent': 99.0}}},
        }), encoding='utf-8')
        output = Path(self.temp.name) / 'out.json'
        script = Path(__file__).resolve().parents[1] / 'report_coverage.py'
        result = subprocess.run([
            sys.executable, str(script), '--lcov', str(self.path),
            '--output', str(output), '--baseline', str(baseline),
        ], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('-99.00 pp', result.stdout)
        self.assertEqual(json.loads(output.read_text())['frontend']['line']['percent'], 0)
