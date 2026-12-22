"""Execute the deploy staging shell and verify its filesystem behavior.

The Jenkinsfile's staging block is extracted and run with fake ``ssh``/``scp``
functions.  The fake remote is a temporary local directory, so the test can
verify success, upload failure and the double-jar guard without Docker or SSH.
"""

from pathlib import Path
import re
import shutil
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[3]
MARKER = '# ── 在部署目标构建镜像并重启容器'


def staging_block():
    source = (ROOT / 'Jenkinsfile').read_text(encoding='utf-8')
    blocks = [
        block for block in re.findall(r"sh '''(.*?)'''", source, re.S)
        if 'stage_dir="$DEPLOY_DIR/.deploy-staging-$BUILD_NUMBER"' in block
    ]
    if len(blocks) != 1:
        raise AssertionError(f'expected one staging shell block, found {len(blocks)}')
    if MARKER not in blocks[0]:
        raise AssertionError('staging shell block marker is missing')
    block = blocks[0].split(MARKER, 1)[0]
    if 'scp "$server_jar"' not in block:
        raise AssertionError('extracted block does not upload the selected jar')
    return block


HARNESS = r'''
set -u
export PATH=/usr/bin:/bin
export DEPLOY_USER=fake
export DEPLOY_HOST=example.invalid
temp_parent=$(cd "${TMPDIR:-/tmp}" && pwd -P)
work=$(mktemp -d "$temp_parent/pandora-staging-test.XXXXXXXX")
case "$work" in
    "$temp_parent"/pandora-staging-test.*) ;;
    *) exit 2 ;;
esac
export DEPLOY_DIR="$work/deploy"
export BUILD_NUMBER=77
trap 'rm -rf -- "$work"' EXIT

mkdir -p "$DEPLOY_DIR/pandora_server/target" "$work/local/pandora_server/target"
mkdir -p "$work/local/pandora_server/scripts" "$work/local/deploy"
printf preflight > "$work/local/pandora_server/scripts/legacy-affiliation-preflight.py"
printf requirements > "$work/local/pandora_server/scripts/legacy-affiliation-requirements.txt"
printf signing-key-helper > "$work/local/deploy/ensure-employee-contract-signing-key.sh"
printf old > "$DEPLOY_DIR/pandora_server/target/server-0.0.1-SNAPSHOT.jar"
runtime_root="$work/runtime-root"
mkdir -p "$runtime_root/opt/wechat/ocr_model" \
    "$runtime_root/opt/wechat-ocr-sdk/bin" \
    "$runtime_root/opt/wechat-ocr-sdk/lib"
for runtime_file in \
    opt/wechat/wxocr \
    opt/wechat/libwxocr.so \
    opt/wechat/libmmmojo.so \
    opt/wechat/libowl.so \
    opt/wechat/ocr_model/text_det_fp16_v2.xnet \
    opt/wechat/ocr_model/text_rec_zh13562_fp16_v2.xnet \
    opt/wechat-ocr-sdk/bin/wechatocr-worker \
    opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1; do
    printf runtime > "$runtime_root/$runtime_file"
done
ln -s libWeChatOCR.so.0.2.1 "$runtime_root/opt/wechat-ocr-sdk/lib/libWeChatOCR.so"
ln -s libWeChatOCR.so.0.2.1 "$runtime_root/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.1"
cd "$work/local"
: > Dockerfile
: > .dockerignore
printf new > pandora_server/target/server-1.0.0.jar
(cd "$runtime_root" && tar -czf "$work/local/pandora_server/target/wechat-ocr-runtime.tar.gz" opt/wechat opt/wechat-ocr-sdk)
(cd "$work/local/pandora_server/target" && sha256sum wechat-ocr-runtime.tar.gz > wechat-ocr-runtime.tar.gz.sha256)
if [ "$MODE" = double ]; then
    printf old > pandora_server/target/server-0.0.1-SNAPSHOT.jar
fi

ssh() {
    printf 'SSH %s\n' "$*" >> "$work/calls.log"
    local command="${@: -1}"
    sh -c "$command"
}

scp() {
    local count=$#
    local destination source actual
    eval "destination=\${$count}"
    printf 'SCP %s\n' "$*" >> "$work/calls.log"
    if [ "${SCP_FAIL:-0}" = 1 ]; then
        return 1
    fi
    actual="${destination#*:}"
    local index=1
    while [ "$index" -lt "$count" ]; do
        eval "source=\${$index}"
        if [ "${actual%/}" != "$actual" ]; then
            mkdir -p "$actual"
            cp "$source" "$actual/$(basename "$source")"
        else
            cp "$source" "$actual"
        fi
        index=$((index + 1))
    done
}

set +e
(
    set -e
__FRAGMENT__
)
rc=$?
set +e

target=""
for jar in "$DEPLOY_DIR/pandora_server/target"/server-*.jar; do
    [ -e "$jar" ] || continue
    target="$target $(basename "$jar")"
done
printf 'RC=%s\n' "$rc"
printf 'TARGET=%s\n' "${target# }"
printf 'CALLS=%s\n' "$(tr '\n' ';' < "$work/calls.log" 2>/dev/null || true)"
'''


class DeploymentStagingBehaviorTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bash = shutil.which('bash')
        if not cls.bash:
            raise unittest.SkipTest('bash is required for the shell behavior test')
        cls.fragment = staging_block()

    def run_staging(self, mode='single', fail_upload=False):
        script = HARNESS.replace('__FRAGMENT__', self.fragment)
        script = f"MODE={mode!r}\nSCP_FAIL={1 if fail_upload else 0}\n" + script
        result = subprocess.run(
            [self.bash, '-s'],
            input=script.encode('utf-8'),
            capture_output=True,
            timeout=30,
        )
        output = result.stdout.decode('utf-8', 'replace')
        values = {}
        for line in output.splitlines():
            if '=' in line:
                key, value = line.split('=', 1)
                values[key] = value
        self.assertIn('RC', values, output + result.stderr.decode('utf-8', 'replace'))
        return result, values

    def test_successful_upload_replaces_old_target_jar(self):
        result, values = self.run_staging()
        self.assertEqual(result.returncode, 0)
        self.assertEqual(values['RC'], '0', values)
        self.assertEqual(values['TARGET'], 'server-1.0.0.jar', values)
        self.assertIn('SCP', values['CALLS'])

    def test_failed_upload_preserves_old_target_jar(self):
        result, values = self.run_staging(fail_upload=True)
        self.assertEqual(result.returncode, 0)
        self.assertNotEqual(values['RC'], '0', values)
        self.assertEqual(values['TARGET'], 'server-0.0.1-SNAPSHOT.jar', values)

    def test_double_local_jar_is_rejected_before_any_upload(self):
        result, values = self.run_staging(mode='double')
        self.assertEqual(result.returncode, 0)
        self.assertNotEqual(values['RC'], '0', values)
        self.assertEqual(values['TARGET'], 'server-0.0.1-SNAPSHOT.jar', values)
        self.assertNotIn('SCP', values['CALLS'])


if __name__ == '__main__':
    unittest.main()
