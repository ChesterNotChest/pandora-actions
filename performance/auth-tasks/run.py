"""Local isolated driver for performance/auth-tasks.jmx.

Environment (all optional except DB_PASSWORD and JMETER_BIN when not in PATH):
  DB_HOST/DB_PORT/DB_ADMIN_USER/DB_ADMIN_PASSWORD/DB_USER/DB_PASSWORD
  JAVA_HOME or JAVA_BIN, JMETER_BIN, APP_JAR, APP_PORT
Each tier creates a fresh database, migrates V1-V48 plus organization preflight
and Flyway startup, seeds the synthetic baseline, runs the JMeter phases and
stores sanitized captures under performance/.runtime/auth-tasks/<run>/<vu>/.
"""
from __future__ import annotations

import bcrypt
import csv
import datetime as dt
import json
import os
import secrets
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import pymysql

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "performance"))
import fixture  # noqa: E402
import facility  # noqa: E402

BENCH = ROOT / "performance" / ".runtime" / "auth-tasks"
EVIDENCE = ROOT / "performance" / "evidence" / "auth-tasks"
JMX = ROOT / "performance" / "auth-tasks.jmx"
FLOW = HERE / "flow.groovy"

DB_HOST = os.environ.get("DB_HOST", "127.0.0.1")
DB_PORT = int(os.environ.get("DB_PORT", "3306"))
DB_ADMIN_USER = os.environ.get("DB_ADMIN_USER", "root")
DB_ADMIN_PASSWORD = os.environ.get("DB_ADMIN_PASSWORD", "")
DB_USER = os.environ.get("DB_USER", "fixture")
DB_PASSWORD = os.environ.get("DB_PASSWORD", "")
APP_PORT = int(os.environ.get("APP_PORT", "18080"))
APP_JAR = Path(os.environ.get("APP_JAR", str(ROOT / "pandora_server" / "target" / "server-1.0.0.jar")))
APP_URL = f"http://127.0.0.1:{APP_PORT}"
PACE_MS = int(os.environ.get("TASK_PACE_MS", "1000"))

JAVA_HOME = os.environ.get("JAVA_HOME")
JAVA_BIN = os.environ.get("JAVA_BIN") or (
    str(Path(JAVA_HOME) / "bin" / ("java.exe" if os.name == "nt" else "java")) if JAVA_HOME else "java")
JMETER_BIN = os.environ.get("JMETER_BIN") or shutil.which("jmeter") or "jmeter"


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def admin_connect():
    return pymysql.connect(host=DB_HOST, port=DB_PORT, user=DB_ADMIN_USER,
                           password=DB_ADMIN_PASSWORD, charset="utf8mb4", autocommit=True)


def task_fetch(db_name: str) -> int:
    with admin_connect() as conn:
        with conn.cursor() as q:
            q.execute("""select coalesce(sum(count_fetch),0)
                         from performance_schema.table_io_waits_summary_by_table
                         where object_schema=%s and object_name='task'""", (db_name,))
            return int(q.fetchone()[0])


def prepare_database(db_name: str, tier: Path):
    with admin_connect() as conn:
        with conn.cursor() as q:
            q.execute(f"drop database if exists `{db_name}`")
            q.execute(f"create database `{db_name}` character set utf8mb4 collate utf8mb4_unicode_ci")
            q.execute("create user if not exists %s@'%%' identified by %s", (DB_USER, DB_PASSWORD))
            q.execute(f"grant all privileges on `{db_name}`.* to %s@'%%'", (DB_USER,))
            q.execute("flush privileges")
    env = base_env(db_name)
    log = tier / "db.log"
    with log.open("wb") as out:
        subprocess.run([JAVA_BIN, "-Dloader.main=com.pandora.server.OrganizationMigrationCli",
                        "-cp", str(APP_JAR), "org.springframework.boot.loader.launch.PropertiesLauncher",
                        "baseline"], cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT, check=True)
        decisions = tier / "decisions.json"
        decisions.write_text("{}\n", encoding="utf-8")
        result = subprocess.run([sys.executable, str(ROOT / "pandora_server" / "scripts" /
                                                     "legacy-affiliation-preflight.py"),
                                 "--decisions", str(decisions)], cwd=ROOT, env=env,
                                capture_output=True, text=True)
        (tier / "preflight.txt").write_text(result.stdout, encoding="utf-8")
        require(result.returncode == 0, "organization preflight failed: " + result.stderr)


def base_env(db_name: str):
    env = os.environ.copy()
    env.update(DB_HOST=DB_HOST, DB_PORT=str(DB_PORT), DB_NAME=db_name,
               DB_USER=DB_USER, DB_PASSWORD=DB_PASSWORD, SERVER_PORT=str(APP_PORT))
    env.update(OSS_BUCKET="runtime-test", OSS_REGION="local", OSS_ENDPOINT="https://localhost",
               OSS_KEY_PREFIX="runtime", OSS_CREDENTIALS_MODE="sts",
               OSS_ACCESS_KEY_ID="unused", OSS_ACCESS_KEY_SECRET="unused",
               OSS_SECURITY_TOKEN="unused")
    if JAVA_HOME:
        env["JAVA_HOME"] = JAVA_HOME
    return env


def start_app(db_name: str, tier: Path, log_name: str):
    log = (tier / log_name).open("ab")
    command = [JAVA_BIN, "-XX:TieredStopAtLevel=1", "-Xms128m", "-Xmx512m", "-jar", str(APP_JAR),
               "--spring.profiles.active=dev,loadtest", "--spring.jpa.show-sql=false",
               "--loadtest.push.sink=" + str((tier / "push-sink.jsonl").resolve()),
               "--logging.level.org.hibernate.SQL=WARN",
               "--logging.level.com.pandora.server=INFO",
               "--server.address=127.0.0.1",
               "--server.tomcat.mbeanregistry.enabled=true",
               "--server.tomcat.threads.max=200",
               "--spring.datasource.hikari.register-mbeans=true"]
    proc = subprocess.Popen(command, cwd=ROOT, env=base_env(db_name), stdout=log,
                            stderr=subprocess.STDOUT)
    deadline = time.time() + 180
    while time.time() < deadline:
        if proc.poll() is not None:
            log.close()
            raise RuntimeError(f"server exited early; see {tier / log_name}")
        try:
            with urllib.request.urlopen(APP_URL + "/actuator/health", timeout=2) as response:
                if response.status == 200 and b'"UP"' in response.read():
                    return proc, log
        except Exception:
            pass
        time.sleep(2)
    stop_app(proc, log)
    raise RuntimeError("server health timeout")


def stop_app(proc, log):
    if proc is not None and proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait(timeout=15)
    if log is not None:
        log.close()


def jmeter_command(args):
    if os.name == "nt" and JMETER_BIN.lower().endswith(".bat"):
        return ["cmd", "/c", JMETER_BIN] + args
    if os.name == "nt" and JMETER_BIN.lower().endswith(("jmeter", "jmeter.sh")):
        bash = os.environ.get("BASH_BIN") or shutil.which("bash") or "bash"
        return [bash, JMETER_BIN] + args
    return [JMETER_BIN] + args


def jmeter_phase(tier: Path, db_name: str, phase: str, window: str, props: dict,
                 password: str, jmx_path=None, flow_path=None):
    capture = tier / phase
    if capture.exists():
        shutil.rmtree(capture)
    capture.mkdir(parents=True)
    jtl = tier / f"{phase}.jtl"
    if jtl.exists():
        jtl.unlink()
    args = ["-n", "-t", str(jmx_path or JMX), "-l", str(jtl), "-j", str(tier / f"{phase}.log"),
            f"-JflowScript={flow_path or FLOW}", f"-JcaptureDir={capture}", f"-JstateDir={tier / 'state'}",
            f"-JmanifestFile={tier / 'manifest.json'}", f"-JbaseUrl={APP_URL}",
            f"-Jwindow={window}"] + [f"-J{k}={v}" for k, v in props.items()]
    env = base_env(db_name)
    env["PERF_PASSWORD"] = password
    # jmeter.bat reserves this name for its bin directory, not its executable.
    env.pop("JMETER_BIN", None)
    before = task_fetch(db_name)
    admin = None
    digests_before = {}
    status_before = {}
    try:
        admin = facility.admin_connect(DB_HOST, DB_PORT, DB_ADMIN_USER, DB_ADMIN_PASSWORD)
        digests_before = facility.mysql_digests(admin, db_name)
        status_before = facility.mysql_status(admin)
    except Exception as error:
        digests_before = {}
        status_before = {"error": str(error)}
    facility_path = tier / "facility-samples.jsonl"
    start_ms = int(time.time() * 1000)
    stdout = tier / f"{phase}.stdout"
    with stdout.open("wb") as out:
        proc = subprocess.Popen(jmeter_command(args), cwd=ROOT, env=env, stdout=out,
                                stderr=subprocess.STDOUT)
        next_sample = time.time()
        while proc.poll() is None:
            now = time.time()
            if now >= next_sample:
                sample = {"window": window, "atMs": int(now * 1000),
                          "jvm": facility.app_metrics(APP_URL)}
                try:
                    sample["mysql"] = facility.mysql_status(admin)
                except Exception as error:
                    sample["mysql"] = {"error": str(error)}
                with facility_path.open("a", encoding="utf-8") as stream:
                    stream.write(json.dumps(sample, ensure_ascii=False) + "\n")
                next_sample = now + 5
            time.sleep(0.2)
        result = subprocess.CompletedProcess(proc.args, proc.returncode)
    end_ms = int(time.time() * 1000)
    final_sample = {"window": window, "atMs": end_ms, "jvm": facility.app_metrics(APP_URL)}
    try:
        if admin is not None:
            final_sample["mysql"] = facility.mysql_status(admin)
            digests_after = facility.mysql_digests(admin, db_name)
            deltas = facility.digest_delta(digests_before, digests_after)
            facility.write_digest_rows(tier / "mysql-digests.csv", window, deltas)
    except Exception as error:
        final_sample["mysql"] = {"error": str(error)}
    with facility_path.open("a", encoding="utf-8") as stream:
        stream.write(json.dumps(final_sample, ensure_ascii=False) + "\n")
    if admin is not None:
        try:
            admin.close()
        except Exception:
            pass
    after = task_fetch(db_name)
    row = dict(window=window, phase=phase, vu=props.get("_vu", props.get("login_threads", "")),
               start_ms=start_ms, end_ms=end_ms, duration_s=round((end_ms - start_ms) / 1000, 3),
               task_fetch=after - before, exit=result.returncode)
    with (tier / "windows.csv").open("a", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(row), lineterminator="\n")
        if stream.tell() == 0:
            writer.writeheader()
        writer.writerow(row)
    require(result.returncode == 0, f"JMeter {phase} failed: see {stdout}")


def merge_samples(tier: Path):
    merged = tier / "samples.csv"
    files = sorted(tier.glob("*/samples-*.csv"))
    header = None
    with merged.open("w", encoding="utf-8", newline="") as out:
        for path in files:
            with path.open(encoding="utf-8", newline="") as stream:
                reader = csv.reader(stream)
                try:
                    head = next(reader)
                except StopIteration:
                    continue
                if header is None:
                    header = head
                    out.write(",".join(header) + "\n")
                require(head == header, f"CSV header mismatch in {path}")
                writer = csv.writer(out, lineterminator="\n")
                for row in reader:
                    writer.writerow(row)
    require(header is not None, "no samples captured")


def run_tier(run_id: str, vu: int, warmup: int, measure: int):
    run_dir = BENCH / run_id
    tier = run_dir / str(vu)
    if tier.exists():
        shutil.rmtree(tier)
    tier.mkdir(parents=True)
    db_name = f"at_{run_id}_{vu}"
    prepare_database(db_name, tier)
    proc, log = start_app(db_name, tier, "server.log")
    try:
        password = secrets.token_urlsafe(20)
        hashed = bcrypt.hashpw(password.encode(), bcrypt.gensalt(12, prefix=b"2a"))
        fixture.seed(DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, db_name, hashed, tier)
        # Fresh state per tier.
        state = tier / "state"
        if state.exists():
            shutil.rmtree(state)
        state.mkdir()

        jmeter_phase(tier, db_name, "login", "login",
                     {"login_threads": vu, "login_loops": 5, "_vu": vu}, password)
        jmeter_phase(tier, db_name, "warmup", "warmup",
                     {"task_threads": vu, "task_duration": warmup, "task_pace_ms": PACE_MS,
                      "reuse_session": "false", "_vu": vu}, password)
        jmeter_phase(tier, db_name, "tasks", "task-load",
                     {"task_threads": vu, "task_duration": measure, "task_pace_ms": PACE_MS,
                      "reuse_session": "true", "_vu": vu}, password)
        if vu == 200:
            jmeter_phase(tier, db_name, "recovery", "recovery",
                         {"task_threads": 10, "task_duration": 180, "task_pace_ms": PACE_MS,
                          "reuse_session": "true", "_vu": 10}, password)
        jmeter_phase(tier, db_name, "prime", "prime",
                     {"prime_threads": vu, "reuse_session": "false", "_vu": vu}, password)
        jmeter_phase(tier, db_name, "stable", "stable",
                     {"stable_threads": vu, "reuse_session": "true", "_vu": vu}, password)
        jmeter_phase(tier, db_name, "mutate", "mutate",
                     {"mutate_threads": vu, "reuse_session": "true", "_vu": vu}, password)

        # Index miss: prime establishes an ETag, controlled restart clears the in-process index,
        # replay performs full computation (task table fetch > 0), control hits early 304 (= 0).
        jmeter_phase(tier, db_name, "index-prime", "index-prime",
                     {"index_threads": 1, "uid": 2, "indexMode": "prime", "_vu": 1}, password)
        stop_app(proc, log)
        proc, log = start_app(db_name, tier, "server-restart.log")
        jmeter_phase(tier, db_name, "index-replay", "index-replay",
                     {"index_threads": 1, "uid": 2, "indexMode": "replay", "_vu": 1}, password)
        jmeter_phase(tier, db_name, "index-control", "index-control",
                     {"index_threads": 1, "uid": 2, "indexMode": "control", "_vu": 1}, password)
    finally:
        stop_app(proc, log)
    merge_samples(tier)
    version = subprocess.run(["git", "rev-parse", "HEAD"], cwd=ROOT, capture_output=True,
                             text=True, check=True).stdout.strip()
    (run_dir / "version.txt").write_text(version + "\n", encoding="utf-8")
    run_dir.mkdir(parents=True, exist_ok=True)


TIERS = {
    2: (60, 60),
    10: (60, 600),
    30: (60, 600),
    50: (60, 600),
    100: (60, 600),
    200: (60, 600),
}
FORMAL_TIERS = (10, 30, 50, 100, 200)


def run(kind: str, selected=None):
    run_id = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dt%H%M%Sz")
    if kind == "calibrate":
        tiers = [(2, *TIERS[2])]
    elif kind == "measure":
        chosen = [int(v) for v in selected] if selected else list(FORMAL_TIERS)
        unknown = [v for v in chosen if v not in TIERS or v == 2]
        if unknown:
            raise SystemExit(f"unknown formal tier(s): {unknown}; choose from {FORMAL_TIERS}")
        tiers = [(vu, *TIERS[vu]) for vu in chosen]
    else:
        raise SystemExit("usage: run.py calibrate|measure [tier ...]|publish <calibration> <measurement>")
    for vu, warmup, measure in tiers:
        print(f"{run_id} tier {vu} warmup={warmup}s measure={measure}s", flush=True)
        run_tier(run_id, vu, warmup, measure)
        print(f"{run_id} tier {vu} done", flush=True)
    print(run_id)


def publish(calibration: str, measurement: str):
    target = EVIDENCE
    for run_name in (calibration, measurement):
        source = BENCH / run_name
        require(source.is_dir(), f"missing run {run_name}")
        dest = target / run_name
        if dest.exists():
            shutil.rmtree(dest)
        dest.mkdir(parents=True)
        for tier in sorted(source.iterdir()):
            if not tier.is_dir():
                continue
            out = dest / tier.name
            out.mkdir()
            for name in ("baseline.json", "manifest.json", "windows.csv", "samples.csv",
                         "facility-samples.jsonl", "mysql-digests.csv"):
                if (tier / name).exists():
                    shutil.copyfile(tier / name, out / name)
            # Keep the JMeter JTL as CSV evidence; sanitize thread names are synthetic perf labels.
            jtl_rows = []
            for jtl in sorted(tier.glob("*.jtl")):
                with jtl.open(encoding="utf-8", newline="") as stream:
                    reader = csv.reader(stream)
                    head = next(reader, None)
                    if head is None:
                        continue
                    if not jtl_rows:
                        jtl_rows.append(head)
                    for row in reader:
                        jtl_rows.append(row)
            if jtl_rows:
                with (out / "requests.jtl").open("w", encoding="utf-8", newline="") as stream:
                    csv.writer(stream, lineterminator="\n").writerows(jtl_rows)
        shutil.copyfile(source / "version.txt", dest / "version.txt")
    (target / "runs.txt").write_text(calibration + "\n" + measurement + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("usage: run.py calibrate|measure [tier ...]|publish <calibration> <measurement>")
    if sys.argv[1] == "publish":
        publish(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "measure":
        run("measure", sys.argv[2:])
    else:
        run(sys.argv[1])
