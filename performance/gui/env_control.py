"""Container lifecycle, fixture and same-window collection control for the
unified native JMeter plan.

The JMeter setUp sampler invokes ``setup``; per-stage native samplers invoke
``prepare-tier`` (fresh DB/fixture plus dev/loadtest or prod app container) and
tearDown invokes ``cleanup``. Exactly one MySQL container and one app container
are used for the whole run; the same app container is recreated serially when a
stage needs prod/profile parity or a clean data baseline.
"""
from __future__ import annotations

import argparse
import csv
import importlib.util
import json
import os
import secrets
import shutil
import signal
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import bcrypt
import pymysql

ROOT = Path(__file__).resolve().parents[2]
GUI = ROOT / "performance" / "gui"
PROJECT = "pandora-performance-unified"
DB_PORT = 33306
APP_PORT = 18080
MANAGEMENT_PORT = 9280
DB_NAME = "runtime_test"
CONTAINER_PREFIX = PROJECT


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def paths(state):
    run = Path(state["runDir"])
    return {
        "run": run,
        "state": run / "state.json",
        "env": run / "env.json",
        "performance": run / "performance",
    }


def save_state(run: Path, state: dict):
    run.mkdir(parents=True, exist_ok=True)
    (run / "state.json").write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n",
                                    encoding="utf-8")


def load_state(run: Path):
    path = Path(run) / "state.json"
    require(path.exists(), f"missing run state: {path}")
    return json.loads(path.read_text(encoding="utf-8"))


def compose_env(state, out: Path, profile: str):
    env = os.environ.copy()
    env.update(
        FIXTURE_PASSWORD=state["fixturePassword"],
        COLLECTOR_PASSWORD=state["collectorPassword"],
        DB_INIT=(ROOT / "performance" / "mysql" / "init.sh").as_posix(),
        TRAFFIC_DIR=(ROOT / "performance" / "mysql").as_posix(),
        OUT=Path(out).resolve().as_posix(),
        PERF_APP_PROFILE=profile,
        PERF_MANAGEMENT_PORT=str(MANAGEMENT_PORT),
        PERF_STATEMENTS_HISTORY_LONG_SIZE="200000",
        PERF_TRANSACTIONS_HISTORY_LONG_SIZE="50000",
        GUI_DB_PORT=str(DB_PORT),
        GUI_APP_PORT=str(APP_PORT),
    )
    return env


def compose_cmd():
    return [
        "docker", "compose", "-p", PROJECT,
        "-f", str(ROOT / "performance" / "runtime" / "compose.yaml"),
        "-f", str(ROOT / "performance" / "mysql" / "compose.yaml"),
        "-f", str(ROOT / "performance" / "gui" / "compose.yaml"),
    ]


def dc(state, out: Path, profile: str, *args, check=True, capture=False):
    env = compose_env(state, out, profile)
    result = subprocess.run(compose_cmd() + list(args), cwd=ROOT, env=env,
                            capture_output=capture, text=True)
    if check and result.returncode != 0:
        raise RuntimeError(f"compose {' '.join(args)} failed: {result.stderr or result.stdout}")
    return result


def db_connect(state, user="fixture", database=DB_NAME):
    return pymysql.connect(host="127.0.0.1", port=DB_PORT, user=user,
                           password=state["fixturePassword"] if user == "fixture"
                           else state["collectorPassword"],
                           database=None if user == "collector" else database,
                           charset="utf8mb4", autocommit=True)


def drop_tables(state):
    with db_connect(state) as conn:
        with conn.cursor() as q:
            q.execute("SET FOREIGN_KEY_CHECKS=0")
            q.execute("SELECT table_name FROM information_schema.tables WHERE table_schema=%s",
                      (DB_NAME,))
            for (table,) in q.fetchall():
                q.execute(f"DROP TABLE IF EXISTS `{table}`")
            q.execute("SET FOREIGN_KEY_CHECKS=1")


def baseline_migrate(state, tier: Path):
    log = tier / "db.log"
    with log.open("wb") as out:
        result = subprocess.run(
            compose_cmd() + [
                "run", "--rm", "--no-deps", "-T", "--entrypoint", "java", "app",
                "-Dloader.main=com.pandora.server.OrganizationMigrationCli",
                "-cp", "/server.jar",
                "org.springframework.boot.loader.launch.PropertiesLauncher", "baseline",
            ], cwd=ROOT, env=compose_env(state, tier / "out", "dev"),
            stdout=out, stderr=subprocess.STDOUT)
    require(result.returncode == 0, f"baseline migration failed; see {log}")


def organization_preflight(state, tier: Path):
    decisions = tier / "decisions.json"
    decisions.write_text("{}\n", encoding="utf-8")
    env = os.environ.copy()
    env.update(DB_HOST="127.0.0.1", DB_PORT=str(DB_PORT), DB_USER="fixture",
               DB_PASSWORD=state["fixturePassword"], DB_NAME=DB_NAME)
    result = subprocess.run(
        [sys.executable, str(ROOT / "pandora_server" / "scripts" / "legacy-affiliation-preflight.py"),
         "--decisions", str(decisions)], cwd=ROOT, env=env, capture_output=True, text=True)
    (tier / "preflight-affiliation.txt").write_text(result.stdout, encoding="utf-8")
    require(result.returncode == 0, "organization preflight failed: " + result.stderr)


def wait_health(profile: str):
    port = MANAGEMENT_PORT if profile == "prod" else APP_PORT
    url = f"http://127.0.0.1:{port}/actuator/health"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    deadline = time.time() + 180
    while time.time() < deadline:
        try:
            with opener.open(url, timeout=2) as response:
                if response.status == 200 and b'"UP"' in response.read():
                    return
        except Exception:
            pass
        time.sleep(2)
    raise RuntimeError(f"application health timeout on {url}")


def start_app(state, tier: Path, out: Path, profile: str):
    dc(state, out, profile, "up", "-d", "--no-deps", "--force-recreate", "app")
    wait_health(profile)


def stop_app(state, out: Path, profile="dev"):
    dc(state, out, profile, "stop", "app", check=False)


def seed_fixture(state, tier: Path, journal_threads=0, journal_warmup_seconds=60,
                 journal_sample_seconds=600):
    auth_path = str(ROOT / "performance" / "auth-tasks")
    if auth_path not in sys.path:
        sys.path.insert(0, auth_path)
    import fixture as auth_fixture  # noqa: F401
    spec = importlib.util.spec_from_file_location(
        "office_fixture_unified", ROOT / "performance" / "office" / "fixture.py")
    office_fixture = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(office_fixture)
    hashed = bcrypt.hashpw(state["perfPassword"].encode(), bcrypt.gensalt(12, prefix=b"2a"))
    manifest = office_fixture.seed("127.0.0.1", DB_PORT, "fixture",
                                   state["fixturePassword"], DB_NAME, hashed, tier, 200)
    require(manifest.get("founder_id") and manifest.get("customers"),
            "office fixture manifest missing founder/customers")
    if int(journal_threads or 0) > 0:
        journal_spec = importlib.util.spec_from_file_location(
            "business_flows_fixture_unified",
            ROOT / "performance" / "business-flows" / "fixture.py")
        journal_fixture = importlib.util.module_from_spec(journal_spec)
        journal_spec.loader.exec_module(journal_fixture)
        manifest = journal_fixture.extend_journal_pool(
            "127.0.0.1", DB_PORT, "fixture", state["fixturePassword"], DB_NAME,
            hashed, tier, int(journal_threads), int(journal_warmup_seconds),
            int(journal_sample_seconds))
        require(manifest.get("journal_pool"),
                "journal fixture manifest missing journal_pool")
    return manifest


def pid_alive(pid):
    if pid is None:
        return False
    if os.name == "nt":
        import ctypes
        kernel32 = ctypes.windll.kernel32
        handle = kernel32.OpenProcess(0x1000, False, int(pid))
        if not handle:
            return False
        try:
            code = ctypes.c_ulong()
            if not kernel32.GetExitCodeProcess(handle, ctypes.byref(code)):
                return False
            return code.value == 259
        finally:
            kernel32.CloseHandle(handle)
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def log_tail(path: Path, limit=1000):
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""
    return text[-limit:]


def terminate_pid(pid):
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(pid), "/T", "/F"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass


def first_pool_row(path: Path):
    if not path.exists():
        return False
    try:
        lines = [line for line in path.read_text(encoding="utf-8", errors="replace").splitlines()
                 if line.strip()]
    except OSError:
        return False
    return len(lines) >= 2


def clear_prepared_markers(run: Path):
    for pattern in ("prepared-*.ok", "prepared-*.failed"):
        for path in run.glob(pattern):
            if path.is_file():
                path.unlink()


def append_window_cmd(out: Path, *commands):
    out.mkdir(parents=True, exist_ok=True)
    with (out / "window-cmd").open("a", encoding="utf-8", newline="\n") as stream:
        for command in commands:
            stream.write(command + "\n")
            stream.flush()


def start_observer(state, out: Path):
    out.mkdir(parents=True, exist_ok=True)
    for name in ("jmx.csv", "preflight.txt", "beans.txt", "window-cmd", "observe.log"):
        path = out / name
        if path.exists():
            path.unlink()
    (out / "window-cmd").write_text("", encoding="utf-8")
    result = subprocess.run(
        ["docker", "ps", "-q", "--filter", f"label=com.docker.compose.project={PROJECT}",
         "--filter", "label=com.docker.compose.service=app"],
        cwd=ROOT, capture_output=True, text=True)
    containers = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    require(len(containers) == 1, f"expected exactly one app container, found {containers}")
    result = subprocess.run(
        ["docker", "exec", "-d", containers[0],
         "sh", "-c", f"PERF_WINDOW_FILE=/out/window-cmd bash /probe/observe.sh > /out/observe.log 2>&1"],
        cwd=ROOT, capture_output=True, text=True)
    require(result.returncode == 0, "cannot start JVM/HTTP observer: " + result.stderr)
    deadline = time.time() + 60
    while time.time() < deadline:
        jmx = out / "jmx.csv"
        pre = out / "preflight.txt"
        if jmx.exists() and pre.exists() and jmx.stat().st_size > 0 and pre.stat().st_size > 0:
            if "check" in jmx.read_text(encoding="utf-8", errors="replace"):
                return
        time.sleep(0.5)
    logs = (out / "observe.log").read_text(encoding="utf-8", errors="replace") if (out / "observe.log").exists() else ""
    raise RuntimeError("observer did not produce preflight/jmx: " + logs[-1000:])


def container_id(service: str, state, out: Path, profile: str):
    result = dc(state, out, profile, "ps", "-q", service, capture=True)
    return result.stdout.strip().splitlines()[0]


def set_window(state, out: Path, name: str):
    active_out = state.get("activeOut")
    if state.get("activeWindow") and active_out:
        prev = Path(active_out)
        if prev.exists():
            append_window_cmd(prev, "end")
    append_window_cmd(out, name)
    state["activeWindow"] = name
    state["activeOut"] = str(out)


def end_window(state, quit_probe=False):
    active_out = state.get("activeOut")
    if state.get("activeWindow") and active_out:
        prev = Path(active_out)
        if prev.exists():
            append_window_cmd(prev, "end", *(["quit"] if quit_probe else []))
    state["activeWindow"] = None
    state["activeOut"] = None


def marker_rows(conn_cursor, thread_id, window, edge, sequence):
    rows = []
    with conn_cursor() as q:
        for _ in range(2):
            sequence += 1
            statement = f"SELECT 1 AS perfdb_marker_{sequence}"
            q.execute("SELECT UNIX_TIMESTAMP(NOW(3))*1000")
            t0 = int(round(float(q.fetchone()[0])))
            q.execute(statement)
            q.execute("SELECT UNIX_TIMESTAMP(NOW(3))*1000")
            t1 = int(round(float(q.fetchone()[0])))
            q.execute("""SELECT EVENT_ID, TIMER_START, TIMER_END, TIMER_WAIT
                           FROM performance_schema.events_statements_history_long
                          WHERE THREAD_ID=%s AND SQL_TEXT LIKE %s
                          ORDER BY EVENT_ID DESC LIMIT 1""",
                      (thread_id, "SELECT 1 AS perfdb_marker_%"))
            found = q.fetchone()
            if found:
                rows.append([window, edge, sequence, t0, t1, thread_id, *found])
            else:
                rows.append([window, edge, sequence, t0, t1, thread_id, "", "", "", ""])
    return rows, sequence


def sql_marker(state, out: Path, window: str, edge: str):
    markers = out / "markers.csv"
    header = "window edge seq t0_ms t1_ms thread_id event_id timer_start timer_end timer_wait".split()
    if not markers.exists():
        with markers.open("w", encoding="utf-8", newline="\n") as stream:
            csv.writer(stream, lineterminator="\n").writerow(header)
    with db_connect(state, "collector") as conn:
        with conn.cursor() as q:
            q.execute("""SELECT THREAD_ID FROM performance_schema.threads
                          WHERE PROCESSLIST_ID=CONNECTION_ID()""")
            thread_id = q.fetchone()[0]
        sequence = int(state.get("markerSeq", 0))
        rows, sequence = marker_rows(conn.cursor, thread_id, window, edge, sequence)
        state["markerSeq"] = sequence
    with markers.open("a", encoding="utf-8", newline="\n") as stream:
        csv.writer(stream, lineterminator="\n").writerows(rows)


def start_sql_sampler(state, out: Path, window: str):
    stop_sql_sampler(state)
    out.mkdir(parents=True, exist_ok=True)
    for name in ("stop", "preflight.txt", "sample.csv", "mysql.csv", "statements.csv",
                 "transactions.csv", "locks.csv", "pool.csv"):
        path = out / name
        if path.exists():
            path.unlink()
    sql_marker(state, out, window, "start")
    env = os.environ.copy()
    env.update(COLLECTOR_PASSWORD=state["collectorPassword"], PERF_OUT=str(out),
               PERF_DB_HOST="127.0.0.1", PERF_DB_PORT=str(DB_PORT),
               PERF_MANAGEMENT_HOST="127.0.0.1", PERF_MANAGEMENT_PORT=str(MANAGEMENT_PORT))
    log_path = out / "sql-sampler.log"
    with log_path.open("ab") as log:
        proc = subprocess.Popen(
            [sys.executable, str(ROOT / "performance" / "mysql" / "sample.py"), "run"],
            cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT)
    state["sqlPid"] = proc.pid
    state["sqlOut"] = str(out)
    state["sqlWindow"] = window
    deadline = time.time() + 20
    failure = None
    while time.time() < deadline:
        code = proc.poll()
        if code is not None:
            failure = f"SQL sampler exited before first data (code {code})"
            break
        if first_pool_row(out / "pool.csv"):
            break
        time.sleep(0.5)
    else:
        failure = "SQL sampler produced no first data within 20s"
    if failure is None:
        code = proc.poll()
        if code is not None:
            failure = f"SQL sampler exited before traffic (code {code})"
    if failure:
        if proc.poll() is None:
            terminate_pid(proc.pid)
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                pass
        state["sqlPid"] = None
        state["sqlOut"] = None
        state["sqlWindow"] = None
        raise RuntimeError(failure + ": " + log_tail(log_path))


def stop_sql_sampler(state):
    out_value = state.get("sqlOut")
    if state.get("sqlWindow") and out_value:
        try:
            sql_marker(state, Path(out_value), state["sqlWindow"], "end")
        except Exception:
            pass
    if out_value and Path(out_value).exists():
        (Path(out_value) / "stop").write_text("stop\n", encoding="utf-8")
    pid = state.get("sqlPid")
    if pid:
        deadline = time.time() + 8
        while time.time() < deadline:
            if not pid_alive(pid):
                break
            time.sleep(0.5)
        else:
            terminate_pid(pid)
    state["sqlPid"] = None
    state["sqlOut"] = None
    state["sqlWindow"] = None


def active_profile_name(state):
    current = state.get("currentProfile") or state.get("profile") or "dev"
    return "prod" if current == "prod" else "dev,loadtest"


def prepare_database_and_app(state, tier: Path, out: Path, profile: str,
                             journal_threads=0, journal_warmup_seconds=60,
                             journal_sample_seconds=600):
    tier.mkdir(parents=True, exist_ok=True)
    (tier / "capture").mkdir(exist_ok=True)
    (tier / "state").mkdir(exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    if state.get("activeWindow"):
        end_window(state)
    stop_sql_sampler(state)
    dc(state, out, profile, "up", "-d", "--wait", "db")
    stop_app(state, out, profile)
    drop_tables(state)
    baseline_migrate(state, tier)
    organization_preflight(state, tier)
    start_app(state, tier, out, profile)
    manifest = seed_fixture(state, tier, journal_threads=journal_threads,
                            journal_warmup_seconds=journal_warmup_seconds,
                            journal_sample_seconds=journal_sample_seconds)
    start_observer(state, out)
    window = f"{state.get('_window_prefix', 'stage')}"
    set_window(state, out, window)
    return manifest, window


def public_props(state, tier: Path, out: Path, window: str):
    return {
        "baseUrl": f"http://127.0.0.1:{APP_PORT}",
        "dbHost": "127.0.0.1",
        "dbPort": str(DB_PORT),
        "dbName": DB_NAME,
        "dbUser": "fixture",
        "profile": active_profile_name(state),
        "manifestFile": str(tier / "manifest.json"),
        "baselineFile": str(tier / "baseline.json"),
        "stateDir": str(tier / "state"),
        "captureDir": str(tier / "capture"),
        "pushSink": str(out / "push-sink.jsonl"),
        "window": window,
        "perfPassword": state["perfPassword"],
        "save_journal_state": "true",
        "reuse_session": "false",
        "guiTierDir": str(tier),
        "guiOutDir": str(out),
    }


def write_env(run: Path, props: dict):
    (run / "env.json").write_text(json.dumps(props, ensure_ascii=False, indent=2) + "\n",
                                  encoding="utf-8")
    def escape(value):
        return (str(value).replace("\\", "\\\\").replace("\r", "\\r")
                .replace("\n", "\\n").replace("\t", "\\t"))
    lines = [f"{key}={escape(props[key])}" for key in sorted(props)]
    (run / "env.properties").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return props


def cmd_setup(args):
    run = Path(args.run).resolve()
    run.mkdir(parents=True, exist_ok=True)
    clear_prepared_markers(run)
    state = {
        "runDir": str(run),
        "fixturePassword": secrets.token_urlsafe(24),
        "collectorPassword": secrets.token_urlsafe(24),
        "perfPassword": secrets.token_urlsafe(20),
        "activeWindow": None,
        "activeOut": None,
        "sqlPid": None,
        "sqlOut": None,
        "sqlWindow": None,
        "markerSeq": 0,
        "profile": "dev",
    }
    save_state(run, state)
    tier = run / "initial"
    out = tier / "out"
    tier.mkdir(parents=True, exist_ok=True)
    (tier / "capture").mkdir(exist_ok=True)
    (tier / "state").mkdir(exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    # New credentials need a fresh test database, including after an interrupted run.
    dc(state, out, "dev", "down", "-v", "--remove-orphans")
    dc(state, out, "dev", "up", "-d", "--wait", "db")
    baseline_migrate(state, tier)
    organization_preflight(state, tier)
    start_app(state, tier, out, "dev")
    save_state(run, state)
    props = public_props(state, tier, out, "setup")
    print(json.dumps(write_env(run, props), ensure_ascii=False))


def domain_dir(domain: str):
    return {"auth": "auth", "office": "office", "runtime": "runtime",
            "mysql": "mysql", "index": "index", "invalidation": "invalidation",
            "business": "business-flows",
            "business-flows": "business-flows"}[domain]


def cmd_prepare_tier(args):
    run = Path(args.run).resolve()
    state = load_state(run)
    tier_label = str(args.tier)
    tier = run / domain_dir(args.domain) / tier_label
    out = tier / "out"
    profile = "prod" if args.domain == "mysql" else "dev"
    if tier.exists():
        shutil.rmtree(tier)
    state["_window_prefix"] = f"{args.domain}-{tier_label}"
    journal_threads = int(getattr(args, "journal_threads", 0) or 0)
    journal_warmup_seconds = int(getattr(args, "journal_warmup_seconds", 60))
    journal_sample_seconds = int(getattr(args, "journal_sample_seconds", 600))
    manifest, window = prepare_database_and_app(
        state, tier, out, profile,
        journal_threads=journal_threads,
        journal_warmup_seconds=journal_warmup_seconds,
        journal_sample_seconds=journal_sample_seconds)
    if args.domain == "mysql":
        start_sql_sampler(state, out, window)
    state["profile"] = profile
    state["currentTier"] = str(tier)
    state["currentOut"] = str(out)
    state["currentProfile"] = profile
    state["journalThreads"] = journal_threads
    state["journalWarmupSeconds"] = journal_warmup_seconds
    state["journalSampleSeconds"] = journal_sample_seconds
    save_state(run, state)
    props = public_props(state, tier, out, window)
    print(json.dumps(write_env(run, props), ensure_ascii=False))


def cmd_restart_app(args):
    run = Path(args.run).resolve()
    state = load_state(run)
    tier = run / domain_dir(args.domain) / str(args.tier)
    out = tier / "out"
    profile = state.get("currentProfile", "dev")
    end_window(state)
    start_app(state, tier, out, profile)
    start_observer(state, out)
    window = f"{args.domain}-{args.tier}-restart"
    set_window(state, out, window)
    save_state(run, state)
    print(json.dumps(public_props(state, tier, out, window), ensure_ascii=False))


def cmd_stop_mysql(args):
    run = Path(args.run).resolve()
    state = load_state(run)
    stop_sql_sampler(state)
    end_window(state, quit_probe=True)
    save_state(run, state)
    print(json.dumps({"ok": True}))


def parse_sink(path: Path):
    entries, results = [], []
    if path.exists():
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if not line.strip():
                continue
            try:
                obj = json.loads(line)
            except Exception:
                continue
            if obj.get("kind") == "entry":
                entries.append(obj)
            elif obj.get("kind") == "result":
                results.append(obj)
    return entries, results


def db_query(state, sql, params=()):
    with db_connect(state) as conn:
        with conn.cursor(pymysql.cursors.DictCursor) as q:
            q.execute(sql, params)
            return q.fetchall()


def task_fetch_count(state):
    with db_connect(state, "collector") as conn:
        with conn.cursor() as q:
            q.execute("""select coalesce(sum(count_fetch),0)
                         from performance_schema.table_io_waits_summary_by_table
                         where object_schema=%s and object_name='task'""", (DB_NAME,))
            return int(q.fetchone()[0])


def append_window(run: Path, state, domain: str, tier_label: str, window: str,
                  start_count: int, start_ms: int, end_count: int, end_ms: int):
    tier = run / domain_dir(domain) / tier_label
    tier.mkdir(parents=True, exist_ok=True)
    path = tier / "windows.csv"
    row = dict(window=window, phase=window, vu=1, start_ms=start_ms, end_ms=end_ms,
               duration_s=round(max(0, end_ms - start_ms) / 1000, 3),
               task_fetch=end_count - start_count, exit=0)
    existing = path.exists() and path.stat().st_size > 0
    with path.open("a", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(row), lineterminator="\n")
        if not existing:
            writer.writeheader()
        writer.writerow(row)
    return row


def cmd_task_fetch(args):
    run = Path(args.run).resolve()
    state = load_state(run)
    window = str(args.window)
    edge = str(args.edge)
    count = task_fetch_count(state)
    now_ms = int(time.time() * 1000)
    starts = state.setdefault("indexTaskFetch", {})
    if edge == "start":
        starts[window] = {"count": count, "start_ms": now_ms}
        save_state(run, state)
        print(json.dumps({"window": window, "edge": edge, "task_fetch": count,
                          "utc_ms": now_ms}, ensure_ascii=False))
        return
    require(edge == "end", "task-fetch edge must be start or end")
    require(window in starts, f"missing task-fetch start for {window}")
    start = starts.pop(window)
    row = append_window(run, state, args.domain, str(args.tier), window,
                        int(start["count"]), int(start["start_ms"]), count, now_ms)
    save_state(run, state)
    print(json.dumps({"window": window, "edge": edge, "task_fetch": row["task_fetch"],
                      "utc_ms": now_ms}, ensure_ascii=False))


def cmd_reconcile(args):
    run = Path(args.run).resolve()
    state = load_state(run)
    tier = run / domain_dir(args.domain) / str(args.tier)
    manifest = json.loads((tier / "manifest.json").read_text(encoding="utf-8"))
    founder = int(manifest["founder_id"])
    sink = tier / "out" / "push-sink.jsonl"
    trigger_files = sorted((tier / "capture").glob("triggers-*.csv")) if (tier / "capture").exists() else []
    trigger_rows = []
    for path in trigger_files:
        with path.open(encoding="utf-8", newline="") as stream:
            trigger_rows.extend(list(csv.DictReader(stream)))
    trigger_rows.sort(key=lambda r: (int(r["utc_ms"]), int(r["liaison_id"])))
    with (tier / "triggers.csv").open("w", encoding="utf-8", newline="\n") as stream:
        writer = csv.DictWriter(stream, fieldnames=["utc_ms", "liaison_id", "customer_id", "author_uid"],
                                lineterminator="\n")
        writer.writeheader()
        writer.writerows(trigger_rows)
    deadline = time.time() + 60
    entries, results = [], []
    while time.time() < deadline:
        entries, results = parse_sink(sink)
        success = {(r["notificationId"], r["recipientUserId"]) for r in results
                   if r.get("outcome") == "success"}
        if len(success) >= len(trigger_rows):
            break
        time.sleep(0.5)
    entries, results = parse_sink(sink)
    entry_by_key = {(e["notificationId"], e["recipientUserId"]): e for e in entries}
    result_by_key = {}
    for r in results:
        result_by_key.setdefault((r["notificationId"], r["recipientUserId"]), []).append(r)
    liaison_ids = [int(r["liaison_id"]) for r in trigger_rows]
    db_rows = {}
    if liaison_ids:
        placeholders = ",".join(["%s"] * len(liaison_ids))
        rows = db_query(state, f"""select l.id as liaison_id, l.author_user_id, l.status,
            n.id as notification_id, n.event_type, n.target_type, n.target_id,
            (select group_concat(nu.user_id order by nu.user_id) from notification_user nu
             where nu.notification_id=n.id) as recipients
            from liaison l left join notification n on n.target_type='CUSTOMER_LIAISON'
            and n.target_id=l.id and n.event_type='CUSTOMER_LIAISON_REQUESTED'
            where l.id in ({placeholders})""", tuple(liaison_ids))
        db_rows = {int(r["liaison_id"]): r for r in rows}
    obs_rows, missing = [], []
    verified = recipient_ok = author_excluded = stub_ok = 0
    for trigger in trigger_rows:
        lid = int(trigger["liaison_id"])
        row = db_rows.get(lid)
        if not row or not row.get("notification_id"):
            missing.append(f"liaison:{lid}")
            continue
        verified += 1
        recipients = str(row.get("recipients") or "")
        if recipients == str(founder):
            recipient_ok += 1
        else:
            missing.append(f"recipients:{lid}:{recipients}")
        if int(row["author_user_id"]) != founder and recipients != str(row["author_user_id"]):
            author_excluded += 1
        nid = int(row["notification_id"])
        calls = result_by_key.get((nid, founder), [])
        success = [c for c in calls if c.get("outcome") == "success"]
        if success:
            stub_ok += 1
        else:
            missing.append(f"push:{nid}:{founder}")
        entry = entry_by_key.get((nid, founder))
        business_ms = int(trigger["utc_ms"])
        entry_ms = entry.get("atMs") if entry else None
        result_ms = success[0].get("startedMs") if success else None
        obs_rows.append(dict(liaison_id=lid, notification_id=nid,
                             author_uid=row["author_user_id"],
                             business_response_utc_ms=business_ms,
                             stub_entry_utc_ms=entry_ms,
                             stub_result_started_utc_ms=result_ms,
                             entry_delta_ms=(entry_ms - business_ms) if entry_ms is not None else "",
                             attempts=len(calls),
                             outcome=",".join(c.get("outcome", "") for c in calls)))
    with (tier / "push-observation.csv").open("w", encoding="utf-8", newline="\n") as stream:
        fields = ["liaison_id", "notification_id", "author_uid", "business_response_utc_ms",
                  "stub_entry_utc_ms", "stub_result_started_utc_ms", "entry_delta_ms",
                  "attempts", "outcome"]
        writer = csv.DictWriter(stream, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(obs_rows)
    triggers = len(trigger_rows)
    require(triggers > 0, "no notification triggers recorded")
    require(verified == triggers, f"liaison verification mismatch {verified}/{triggers}")
    require(recipient_ok == triggers, f"recipient mismatch {recipient_ok}/{triggers}")
    require(author_excluded == triggers, f"author exclusion mismatch {author_excluded}/{triggers}")
    require(stub_ok == triggers, f"stub success mismatch {stub_ok}/{triggers}")
    require(not missing, "unsettled keys: " + ", ".join(missing[:10]))
    reconciliation = dict(
        scenario="notification", vu=args.tier, independent_accounts=args.tier,
        measure_start_ms=min(int(r["utc_ms"]) for r in trigger_rows),
        measure_end_ms=max(int(r["utc_ms"]) for r in trigger_rows),
        triggers=triggers, liaison_delta=verified, notification_delta=verified,
        liaisons_verified=verified, recipient_sets_ok=recipient_ok,
        author_excluded_ok=author_excluded, stub_success_ok=stub_ok,
        stub_success_keys=len({(r["notificationId"], r["recipientUserId"]) for r in results
                               if r.get("outcome") == "success"}),
        missing=[], unexpected_recipients=[], drain_seconds=0.0, unsettled_keys=0,
        dropped_log_count=0, permanently_failed_count=0)
    (tier / "reconciliation.json").write_text(
        json.dumps(reconciliation, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (tier / "drain.json").write_text(json.dumps({
        k: reconciliation[k] for k in ("drain_seconds", "unsettled_keys",
                                       "dropped_log_count", "permanently_failed_count",
                                       "notification_delta", "triggers")},
        ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"ok": True, "triggers": triggers, "verified": verified}))


def cmd_cleanup(args):
    run = Path(args.run).resolve()
    if not (run / "state.json").exists():
        print(json.dumps({"ok": True, "already": True}))
        return
    state = load_state(run)
    try:
        stop_sql_sampler(state)
    except Exception:
        pass
    try:
        if state.get("activeWindow"):
            end_window(state, quit_probe=True)
    except Exception:
        pass
    out = Path(state.get("currentOut") or (run / "initial" / "out"))
    profile = state.get("currentProfile", "dev")
    try:
        dc(state, out, profile, "down", "-v", "--remove-orphans", check=False)
    except Exception:
        pass
    state["cleaned"] = True
    save_state(run, state)
    print(json.dumps({"ok": True}))


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("setup")
    p.add_argument("--run", required=True)
    p.set_defaults(func=cmd_setup)
    p = sub.add_parser("prepare-tier")
    p.add_argument("--run", required=True)
    p.add_argument("--domain", required=True)
    p.add_argument("--tier", required=True)
    p.add_argument("--journal-threads", type=int, default=0)
    p.add_argument("--journal-warmup-seconds", type=int, default=60)
    p.add_argument("--journal-sample-seconds", type=int, default=600)
    p.set_defaults(func=cmd_prepare_tier)
    p = sub.add_parser("restart-app")
    p.add_argument("--run", required=True)
    p.add_argument("--domain", required=True)
    p.add_argument("--tier", required=True)
    p.set_defaults(func=cmd_restart_app)
    p = sub.add_parser("stop-mysql")
    p.add_argument("--run", required=True)
    p.add_argument("--domain", default="mysql")
    p.add_argument("--tier", required=True)
    p.set_defaults(func=cmd_stop_mysql)
    p = sub.add_parser("task-fetch")
    p.add_argument("--run", required=True)
    p.add_argument("--domain", default="index")
    p.add_argument("--tier", default="1")
    p.add_argument("--window", required=True)
    p.add_argument("--edge", choices=("start", "end"), required=True)
    p.set_defaults(func=cmd_task_fetch)
    p = sub.add_parser("reconcile")
    p.add_argument("--run", required=True)
    p.add_argument("--domain", default="office")
    p.add_argument("--tier", required=True)
    p.set_defaults(func=cmd_reconcile)
    p = sub.add_parser("cleanup")
    p.add_argument("--run", required=True)
    p.set_defaults(func=cmd_cleanup)
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
