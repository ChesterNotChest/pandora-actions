import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from client_artifact import INPUTS, GENERATED, SNAPSHOTS, create_manifest, verify_manifest, source_commit


class ClientArtifactTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        for relative in INPUTS:
            self.write(relative, 'generator input\n')
        for relative in SNAPSHOTS:
            self.write(relative, json.dumps({'openapi': '3.1.0', 'paths': {}}))
        self.write(GENERATED + '/openapi.swagger.dart', '// generated\n')
        self.write(GENERATED + '/analysis_options.yaml', 'analyzer: {}\n')
        self.commit = 'a' * 40
        self.versions = {'frameworkVersion': '3.47.5', 'dartSdkVersion': '3.13.4'}
        self.manifest = create_manifest(self.root, self.commit, self.versions)

    def write(self, relative, text):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(text.encode('utf-8'))

    def test_complete_output_and_versions_roundtrip(self):
        verify_manifest(self.root, self.manifest, self.commit)
        self.assertEqual(len(self.manifest['files']), 4)
        self.assertEqual(self.manifest['toolchain'], self.versions)
        self.assertIn('sha256', self.manifest['files'][SNAPSHOTS[0]])

    def test_generated_analysis_options_template_is_a_recorded_input(self):
        self.assertIn(
            'pandora_actions/tool/templates/generated_analysis_options.yaml',
            INPUTS,
        )

    def test_modified_missing_and_extra_outputs_rejected(self):
        path = self.root / GENERATED / 'openapi.swagger.dart'
        for action in ['modify', 'remove', 'extra']:
            with self.subTest(action=action):
                self.write(GENERATED + '/openapi.swagger.dart', '// generated\n')
                extra = self.root / GENERATED / 'unexpected.dart'
                if extra.exists():
                    extra.unlink()
                if action == 'modify':
                    path.write_text('// edited', encoding='utf-8')
                elif action == 'remove':
                    path.unlink()
                else:
                    extra.write_text('// extra', encoding='utf-8')
                with self.assertRaises(ValueError):
                    verify_manifest(self.root, self.manifest, self.commit)

    def test_different_source_and_configuration_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Source commit mismatch'):
            verify_manifest(self.root, self.manifest, 'b' * 40)
        self.write(INPUTS[1], 'different lockfile')
        with self.assertRaisesRegex(ValueError, 'inputs differ'):
            verify_manifest(self.root, self.manifest, self.commit)

    def test_windows_input_line_endings_accept_linux_manifest(self):
        for relative in INPUTS:
            self.write(relative, 'generator input\r\n')
        verify_manifest(self.root, self.manifest, self.commit)
        self.assertEqual(create_manifest(self.root, self.commit, self.versions), self.manifest)
        self.write(INPUTS[0], 'changed input\r\n')
        with self.assertRaisesRegex(ValueError, 'inputs differ'):
            verify_manifest(self.root, self.manifest, self.commit)

    def test_output_bytes_remain_exact_with_normalized_inputs(self):
        self.write(GENERATED + '/openapi.swagger.dart', '// generated\r\n')
        with self.assertRaisesRegex(ValueError, 'Generated output differs'):
            verify_manifest(self.root, self.manifest, self.commit)

    def test_missing_or_unknown_input_fingerprint_mode_rejected(self):
        for mode in [None, 'raw-bytes']:
            damaged = copy.deepcopy(self.manifest)
            if mode is None:
                damaged.pop('inputHashMode')
            else:
                damaged['inputHashMode'] = mode
            with self.subTest(mode=mode), self.assertRaisesRegex(ValueError, 'fingerprint mode'):
                verify_manifest(self.root, damaged, self.commit)

    def test_contract_snapshots_must_match(self):
        self.write(SNAPSHOTS[1], json.dumps({'openapi': '3.1.0', 'paths': {'/changed': {}}}))
        with self.assertRaisesRegex(ValueError, 'snapshots differ'):
            create_manifest(self.root, self.commit, self.versions)

    def test_missing_provenance_and_unknown_format_rejected(self):
        for key in ['frameworkVersion', 'dartSdkVersion']:
            damaged = copy.deepcopy(self.manifest)
            damaged['toolchain'].pop(key)
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'provenance'):
                verify_manifest(self.root, damaged, self.commit)
        damaged = dict(self.manifest, formatVersion=999)
        with self.assertRaisesRegex(ValueError, 'format'):
            verify_manifest(self.root, damaged, self.commit)

    def test_output_cannot_follow_symlink_outside_checkout(self):
        with tempfile.TemporaryDirectory() as outside:
            file = Path(outside) / 'outside.dart'
            file.write_text('// outside', encoding='utf-8')
            link = self.root / GENERATED / 'outside.dart'
            try:
                link.symlink_to(file)
            except OSError as error:
                self.skipTest(f'Symlinks unavailable: {error}')
            with self.assertRaisesRegex(ValueError, 'outside checkout'):
                create_manifest(self.root, self.commit, self.versions)

    def test_uncommitted_source_is_not_attributed_to_head(self):
        def git(*args):
            return subprocess.check_output(['git', *args], cwd=self.root, text=True).strip()
        git('init', '-q')
        git('add', '.')
        git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid',
            '-c', 'core.hooksPath=/dev/null', 'commit', '-qm', 'fixture')
        head = source_commit(self.root)
        self.write(SNAPSHOTS[0], '{}')
        self.assertEqual(source_commit(self.root), head)
        self.write(INPUTS[0], 'modified source')
        with self.assertRaisesRegex(ValueError, 'Uncommitted source'):
            source_commit(self.root)
        git('checkout', '--', INPUTS[0])
        self.write('untracked-source.txt', 'uncommitted')
        with self.assertRaisesRegex(ValueError, 'Uncommitted source'):
            source_commit(self.root)


if __name__ == '__main__':
    unittest.main()
