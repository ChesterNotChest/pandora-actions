"""六条业务链的运行器：绑定共享 GUI 会话、校验夹具与键池、启动 JMeter 并汇总脱敏证据。"""
from __future__ import annotations

import argparse
import csv
import json
import math
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import pymysql

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from checks import (  # noqa: E402
    check_calendar_capture,
    check_journal_keys,
    check_run_report,
)
from validate import (  # noqa: E402
    DEFAULT_SAMPLE_SECONDS,
    DEFAULT_WARMUP_SECONDS,
    SCENARIOS,
    ValidationError,
    load_value,
    validate_jmeter_props,
    validate_run_context,
    validate_session,
)

JMX = ROOT / "performance" / "business-flows.jmx"
FLOW = HERE / "flow.groovy"
THREAD_PROPS = {
    "task-query": "task_query_threads",
    "task-write": "task_write_threads",
    "task-calendar-browse": "task_calendar_threads",
    "journal-write": "journal_threads",
    "customer-query": "customer_query_threads",
    "task-review-and-acceptance": "task_review_threads",
}


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def write_json(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def resolve_jmeter(explicit=None):
    candidates = []
    if explicit:
        candidates.append(str(explicit))
    if os.environ.get("JMETER"):
        candidates.append(os.environ["JMETER"])
    if os.environ.get("JMETER_HOME"):
        candidates.append(str(Path(os.environ["JMETER_HOME"]) / "bin" / "jmeter"))
        candidates.append(str(Path(os.environ["JMETER_HOME"]) / "bin" / "jmeter.bat"))
    candidates.extend(["jmeter", "jmeter.bat"])
    for candidate in candidates:
        found = shutil.which(candidate)
        if found:
            return found
        path = Path(candidate)
        if path.is_file():
            return str(path)
    raise RuntimeError(
        "未找到 JMeter 5.6.3 可执行文件。请通过 --jmeter 或 JMETER_HOME 指定；"
        "当前共享 GUI Docker/JMeter 运行环境缺失。"
    )


def session_paths(run_dir: Path):
    env_path = run_dir / "env.json"
    state_path = run_dir / "state.json"
    require(env_path.exists(), f"缺少统一 GUI 会话 env.json: {env_path}")
    require(state_path.exists(), f"缺少统一 GUI 会话 state.json: {state_path}")
    env = read_json(env_path)
    state = read_json(state_path)
    manifest_file = Path(env.get("manifestFile") or "")
    baseline_file = Path(env.get("baselineFile") or (manifest_file.parent / "baseline.json"))
    require(manifest_file.is_file(), f"manifest 不存在: {manifest_file}")
    require(baseline_file.is_file(), f"baseline 不存在: {baseline_file}")
    manifest = read_json(manifest_file)
    baseline = read_json(baseline_file)
    return env, state, manifest, baseline, manifest_file, baseline_file


def db_connection(env, state):
    host = str(env.get("dbHost") or "127.0.0.1")
    port = int(env.get("dbPort") or 33306)
    user = str(env.get("dbUser") or "fixture")
    password = state.get("fixturePassword")
    database = str(env.get("dbName") or "runtime_test")
    require(password, "会话 state 缺少 fixturePassword，无法连接 MySQL")
    return pymysql.connect(host=host, port=port, user=user, password=password,
                           database=database, charset="utf8mb4", autocommit=True)


def db_scalar(env, state, sql, params=()):
    with db_connection(env, state) as conn:
        with conn.cursor() as q:
            q.execute(sql, params)
            row = q.fetchone()
            return row[0] if row else 0


def db_rows(env, state, sql, params=()):
    with db_connection(env, state) as conn:
        with conn.cursor(pymysql.cursors.DictCursor) as q:
            q.execute(sql, params)
            return list(q.fetchall())


def preflight_database(env, state, manifest, scenario, threads, warmup_seconds, sample_seconds):
    """采样前核对业务日为空、日志账号与 manifest 实际一致，拒绝不匹配运行。"""
    day = str(manifest["day"])
    if scenario == "journal-write":
        existing = int(db_scalar(env, state,
                                 "select count(*) from journal where business_date=%s", (day,)))
        require(existing == 0, f"业务日 {day} 数据库已有 {existing} 条日志，拒绝运行")
        pool = manifest.get("journal_pool") or {}
        dept_id = int((pool.get("department") or {}).get("dept_id") or 0)
        require(dept_id > 0, "manifest 缺少日志专用部门 ID")
        keys = []
        for win in ("warmup", "sample"):
            for entry in ((pool.get("windows") or {}).get(win) or {}).get("keys") or []:
                if int(entry.get("thread", -1)) < int(threads):
                    keys.append(entry)
        require(keys, "没有可用于本次线程数的日志键")
        placeholders = ",".join(["%s"] * len(keys))
        rows = db_rows(env, state, f"""select u.user_id, u.username, u.department_id,
                   u.position_name, u.status, u.department_id as dept_id
                   from app_user u where u.username in ({placeholders})""",
                       tuple(k["username"] for k in keys))
        by_name = {r["username"]: r for r in rows}
        for key in keys:
            row = by_name.get(key["username"])
            require(row is not None, f"manifest 日志账号在数据库中不存在: {key['username']}")
            require(int(row["user_id"]) == int(key["user_id"]),
                    f"日志账号实际主键与 manifest 不一致: {key['username']}")
            require(int(row["department_id"]) == dept_id,
                    f"日志账号部门与专用部门不一致: {key['username']}")
            require(row["position_name"] == "员工" and row["status"] == "ENABLED",
                    f"日志账号职位或状态无效: {key['username']}")
        pool_existing = int(db_scalar(env, state, """select count(*) from journal j
                join app_user u on u.user_id=j.creator_id
                where u.username like %s and j.business_date=%s""", ("perfjournal-%", day)))
        require(pool_existing == 0, f"日志账号在业务日 {day} 已有 {pool_existing} 条日志")
        return {"existing_journal_on_business_date": existing, "pool_accounts_verified": len(keys)}
    # 其他链也要求原业务夹具完整，避免在残留或错配环境中采样。
    require(int(db_scalar(env, state, "select count(*) from app_user")) >= 202,
            "原业务夹具账号不完整")
    require(int(db_scalar(env, state, "select count(*) from customer")) == 200,
            "原客户夹具必须为 200 个")
    return {"business_fixture_verified": True}


def clean_capture_files(capture_dir, state_dir, scenario):
    capture_dir = Path(capture_dir)
    state_dir = Path(state_dir)
    capture_dir.mkdir(parents=True, exist_ok=True)
    state_dir.mkdir(parents=True, exist_ok=True)
    for path in capture_dir.glob(f"samples-{scenario}-*.csv"):
        path.unlink()
    for path in state_dir.glob(f"business-{scenario}-*.json"):
        path.unlink()


def merge_samples(capture_dir: Path, scenario: str, threads: int, output: Path):
    files = [capture_dir / f"samples-{scenario}-{i}.csv" for i in range(int(threads))]
    missing = [str(p) for p in files if not p.exists()]
    require(not missing, "缺少线程样本文件: " + ", ".join(missing))
    rows = []
    header = None
    for path in files:
        with path.open(encoding="utf-8", newline="") as stream:
            reader = csv.DictReader(stream)
            if header is None:
                header = reader.fieldnames
            for row in reader:
                rows.append(row)
    require(header, "样本文件为空")
    rows.sort(key=lambda r: (
        int(float(r.get("started_ms") or 0)),
        int(float(r.get("thread") or 0)),
        0 if str(r.get("sample_type")) == "chain" else 1,
        str(r.get("step") or ""),
    ))
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("w", encoding="utf-8", newline="\n") as stream:
        writer = csv.DictWriter(stream, fieldnames=header, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    return rows


def percentile(values, pct):
    if not values:
        return 0.0
    ordered = sorted(values)
    index = max(0, int(math.ceil(pct / 100.0 * len(ordered))) - 1)
    return round(float(ordered[index]), 3)


def summarize_rows(rows, scenario, window_name, window_seconds, group_by):
    selected = [r for r in rows
                if r.get("scenario", scenario) == scenario
                and r.get("window") == window_name
                and group_by(r)]
    count = len(selected)
    if count == 0:
        return {"count": 0, "p95_ms": 0.0, "throughput_per_s": 0.0,
                "error_rate": 0.0, "min_ms": 0.0, "max_ms": 0.0, "avg_ms": 0.0}
    elapsed = [float(r.get("elapsed_ms") or 0) for r in selected]
    success = sum(1 for r in selected if str(r.get("success", "1")).lower() in ("1", "true", "yes"))
    errors = count - success
    return {
        "count": count,
        "success_count": success,
        "error_count": errors,
        "p95_ms": percentile(elapsed, 95),
        "p50_ms": percentile(elapsed, 50),
        "min_ms": round(min(elapsed), 3),
        "max_ms": round(max(elapsed), 3),
        "avg_ms": round(sum(elapsed) / len(elapsed), 3),
        "throughput_per_s": round(count / window_seconds, 3) if window_seconds > 0 else 0.0,
        "error_rate": round(errors / count, 6),
    }


def build_metrics(rows, scenario, threads, warmup_seconds, sample_seconds, run_start_ms):
    sample_start_ms = int(run_start_ms) + int(warmup_seconds) * 1000
    sample_end_ms = sample_start_ms + int(sample_seconds) * 1000
    window_seconds = float(sample_seconds)
    chain = summarize_rows(
        rows, scenario, "sample", window_seconds,
        lambda r: str(r.get("sample_type", "")).lower() in ("chain", "whole")
        and str(r.get("step", "chain")) == "chain")
    steps = {}
    step_names = sorted({str(r.get("step") or "") for r in rows
                         if r.get("window") == "sample"
                         and str(r.get("sample_type", "")).lower() not in ("chain", "whole")
                         and r.get("step")})
    for step_name in step_names:
        steps[step_name] = summarize_rows(
            rows, scenario, "sample", window_seconds,
            lambda r, name=step_name: str(r.get("sample_type", "")).lower() not in ("chain", "whole")
            and str(r.get("step") or "") == name)
    warmup_chain = summarize_rows(
        rows, scenario, "warmup", float(warmup_seconds or 1),
        lambda r: str(r.get("sample_type", "")).lower() in ("chain", "whole")
        and str(r.get("step", "chain")) == "chain") if warmup_seconds else None
    return {
        "window_seconds": window_seconds,
        "sample_start_ms": sample_start_ms,
        "sample_end_ms": sample_end_ms,
        "chain": chain,
        "steps": steps,
        "warmup_chain": warmup_chain,
        "aggregation": {
            "chain_metric_excludes_step_samples": True,
            "step_metric_separate": True,
            "no_double_count": True,
            "note": "整链只统计 sample_type=chain 样本；步骤只统计 sample_type=step 样本，二者不合并吞吐。",
        },
    }


def jmeter_command(jmeter, env, scenario, threads, warmup_seconds, sample_seconds,
                   evidence_dir: Path, manifest_file: Path, jmeter_props,
                   capture_dir: Path, state_dir: Path, calendar_capture: Path):
    args = [
        jmeter, "-n", "-t", str(JMX),
        "-l", str(evidence_dir / "results.jtl"),
        "-j", str(evidence_dir / "jmeter.log"),
        "-JbaseUrl=" + str(env["baseUrl"]),
        "-JdbHost=" + str(env["dbHost"]),
        "-JdbPort=" + str(env["dbPort"]),
        "-JdbName=" + str(env["dbName"]),
        "-Jprofile=" + str(env["profile"]),
        "-JmanifestFile=" + str(manifest_file),
        "-JcaptureDir=" + str(capture_dir),
        "-JstateDir=" + str(state_dir),
        "-Jwarmup_seconds=" + str(warmup_seconds),
        "-Jsample_seconds=" + str(sample_seconds),
        "-Jexpected_threads=" + str(threads),
        "-JflowScript=" + str(FLOW),
        "-JcalendarCapture=" + str(calendar_capture),
        "-Jpace_ms=" + str(jmeter_props.get("pace_ms", "1000")),
        "-Jiterations=" + str(jmeter_props.get("iterations", 0)),
        "-J" + THREAD_PROPS[scenario] + "=" + str(threads),
    ]
    # 未选场景线程数均为 0（JMX 默认值），仅当前场景设置线程属性。
    return args


def parse_meta(state_dir: Path, scenario: str, threads: int):
    metas = []
    for i in range(int(threads)):
        path = state_dir / f"business-{scenario}-{i}.json"
        require(path.exists(), f"缺少线程运行元数据: {path}")
        metas.append(read_json(path))
    run_starts = {int(m.get("run_start_ms") or 0) for m in metas}
    require(len(run_starts) == 1 and next(iter(run_starts)) > 0,
            f"线程运行起点不一致: {sorted(run_starts)}")
    return metas, next(iter(run_starts))


def verify_journal_db(env, state, manifest, rows):
    create_rows = [r for r in rows
                   if r.get("scenario") == "journal-write"
                   and str(r.get("step")) == "journal-create"
                   and str(r.get("success", "1")).lower() in ("1", "true", "yes")]
    user_ids = sorted({int(r["user_id"]) for r in create_rows})
    if not user_ids:
        return []
    placeholders = ",".join(["%s"] * len(user_ids))
    db = db_rows(env, state, f"""select id as journal_id, creator_id as user_id,
               business_date, content from journal
               where business_date=%s and creator_id in ({placeholders})
               order by creator_id""", (manifest["day"], *user_ids))
    for row in db:
        if row.get("business_date") is not None:
            row["business_date"] = str(row["business_date"])
        row["journal_id"] = int(row["journal_id"])
        row["user_id"] = int(row["user_id"])
    return db


def run_single(args):
    run_dir = Path(args.run).resolve()
    env, state, manifest, baseline, manifest_file, baseline_file = session_paths(run_dir)
    scenario = args.scenario
    require(scenario in SCENARIOS, f"未知场景: {scenario}")
    threads = int(args.threads)
    warmup_seconds = int(args.warmup_seconds)
    sample_seconds = int(args.sample_seconds)
    require(not args.iterations or warmup_seconds == 0, "--iterations requires --warmup-seconds 0")
    if args.business_date:
        expected_date = args.business_date
    else:
        # 使用 manifest 的业务日作为明确传入值，同时要求与当前中国业务日一致。
        from validate import business_date_today
        expected_date = business_date_today()
    validate_session(env, state=state)
    jmeter_props = {
        "baseUrl": env["baseUrl"], "dbHost": env["dbHost"],
        "dbPort": env["dbPort"], "dbName": env["dbName"],
        "profile": env["profile"],
    }
    validate_jmeter_props(jmeter_props, env, require_all=True)
    validate_run_context(env, state=state, manifest=manifest, baseline=baseline,
                         scenario=scenario, threads=threads,
                         warmup_seconds=warmup_seconds, sample_seconds=sample_seconds,
                         jmeter_props=jmeter_props,
                         expected_business_date=expected_date,
                         require_journal_pool=(scenario == "journal-write"))
    if scenario == "journal-write":
        # 校验通过后再查询数据库空日志与账号主键匹配。
        preflight = preflight_database(env, state, manifest, scenario, threads,
                                       warmup_seconds, sample_seconds)
    else:
        preflight = preflight_database(env, state, manifest, scenario, threads,
                                       warmup_seconds, sample_seconds)
    calendar_capture = (Path(args.calendar_capture).resolve()
                        if getattr(args, "calendar_capture", None)
                        else HERE / "calendar-capture.json")
    if scenario == "task-calendar-browse":
        capture_check = check_calendar_capture(
            capture=calendar_capture, jmx=JMX, flow=FLOW)
    else:
        capture_check = None

    jmeter = resolve_jmeter(args.jmeter)
    label = args.label or ("calibration" if threads in (1, 2) else str(threads))
    evidence_root = Path(args.evidence_dir or (ROOT / "performance" / "evidence" / "business-flows")).resolve()
    evidence_dir = evidence_root / scenario / label
    if evidence_dir.exists():
        shutil.rmtree(evidence_dir)
    evidence_dir.mkdir(parents=True)
    capture_dir = Path(env.get("captureDir") or (evidence_dir / "capture"))
    state_dir = Path(env.get("stateDir") or (evidence_dir / "state"))
    clean_capture_files(capture_dir, state_dir, scenario)
    jmeter_props_for_cmd = dict(jmeter_props)
    jmeter_props_for_cmd["pace_ms"] = args.pace_ms
    jmeter_props_for_cmd["iterations"] = args.iterations
    cmd = jmeter_command(jmeter, env, scenario, threads, warmup_seconds, sample_seconds,
                         evidence_dir, manifest_file, jmeter_props_for_cmd,
                         capture_dir, state_dir, calendar_capture)
    child_env = os.environ.copy()
    child_env["PERF_PASSWORD"] = state.get("perfPassword") or ""
    # JMeter 5.6.3 的批处理脚本从 PATH 选择 java；若用户设置 JAVA_HOME，优先使用。
    if os.environ.get("JAVA_HOME"):
        java_bin = Path(os.environ["JAVA_HOME"]) / "bin"
        if java_bin.is_dir():
            child_env["PATH"] = str(java_bin) + os.pathsep + child_env.get("PATH", "")
    timeout = warmup_seconds + sample_seconds + 240
    started_epoch = int(time.time() * 1000)
    with (evidence_dir / "jmeter-stdout.log").open("wb") as out:
        proc = subprocess.run(cmd, cwd=ROOT, env=child_env, stdout=out,
                              stderr=subprocess.STDOUT, timeout=timeout)
    if proc.returncode != 0:
        raise RuntimeError(f"JMeter 运行失败，退出码 {proc.returncode}，见 {evidence_dir / 'jmeter-stdout.log'}")
    metas, run_start_ms = parse_meta(state_dir, scenario, threads)
    rows = merge_samples(capture_dir, scenario, threads, evidence_dir / "samples.csv")
    metrics = build_metrics(rows, scenario, threads, warmup_seconds, sample_seconds, run_start_ms)
    # 预期整链指标必须存在。
    require(metrics["chain"]["count"] > 0, "正式采样窗口没有整链样本")
    db_evidence = []
    checks = {}
    if scenario == "journal-write":
        db_evidence = verify_journal_db(env, state, manifest, rows)
        write_json(evidence_dir / "journal-db.json",
                   {"business_date": manifest["day"], "rows": db_evidence})
        checks["journal_keys"] = check_journal_keys(
            evidence_dir / "samples.csv", manifest, baseline=baseline,
            threads=threads, warmup_seconds=warmup_seconds,
            sample_seconds=sample_seconds, expected_business_date=expected_date,
            db_rows=db_evidence)
    if capture_check is not None:
        checks["calendar_capture"] = capture_check
    fatal = [m for m in metas if m.get("fatal_error")]
    write_json(evidence_dir / "run.json", {
        "scenario": scenario,
        "label": label,
        "threads": threads,
        "warmup_seconds": warmup_seconds,
        "sample_seconds": sample_seconds,
        "session": {
            "baseUrl": env["baseUrl"], "dbHost": env["dbHost"],
            "dbPort": env["dbPort"], "dbName": env["dbName"],
            "profile": env["profile"], "manifestFile": str(manifest_file.name),
            "baselineFile": str(baseline_file.name),
        },
        "preflight": preflight,
        "run_start_ms": run_start_ms,
        "started_epoch_ms": started_epoch,
        "sample_start_ms": metrics["sample_start_ms"],
        "sample_end_ms": metrics["sample_end_ms"],
        "window_seconds": metrics["window_seconds"],
        "thread_metadata": [{k: m.get(k) for k in
                             ("scenario", "thread", "warmup_seconds", "sample_seconds",
                              "failed", "fatal_error")} for m in metas],
        "metrics": {"chain": metrics["chain"], "steps": metrics["steps"],
                    "warmup_chain": metrics["warmup_chain"]},
        "aggregation": metrics["aggregation"],
        "checks": checks,
        "fatal_errors": [m.get("fatal_error") for m in fatal if m.get("fatal_error")],
        "samples_file": "samples.csv",
        "evidence_path": str(evidence_dir),
    })
    write_json(evidence_dir / "metrics.json", {
        "scenario": scenario, "threads": threads,
        "warmup_seconds": warmup_seconds, "sample_seconds": sample_seconds,
        "window_seconds": metrics["window_seconds"],
        "sample_start_ms": metrics["sample_start_ms"],
        "sample_end_ms": metrics["sample_end_ms"],
        "metrics": {"chain": metrics["chain"], "steps": metrics["steps"],
                    "warmup_chain": metrics["warmup_chain"]},
        "aggregation": metrics["aggregation"],
    })
    write_json(evidence_dir / "checks.json", checks)
    print(json.dumps({
        "ok": not fatal,
        "scenario": scenario,
        "threads": threads,
        "evidence": str(evidence_dir),
        "chain": metrics["chain"],
        "step_count": len(metrics["steps"]),
        "checks": list(checks.keys()),
        "fatal_errors": [m.get("fatal_error") for m in fatal if m.get("fatal_error")],
    }, ensure_ascii=False, indent=2))
    if fatal:
        raise RuntimeError("线程出现致命错误: " + "; ".join(str(m.get("fatal_error")) for m in fatal))
    return evidence_dir


def build_summary(evidence_root: Path, output: Path = None):
    scenarios = {}
    for scenario in SCENARIOS:
        scenario_dir = evidence_root / scenario
        entry = {"calibration": None, "tiers": {}}
        if scenario_dir.exists():
            for label_dir in sorted(scenario_dir.iterdir()):
                run_file = label_dir / "run.json"
                if not run_file.exists():
                    continue
                run = read_json(run_file)
                record = {
                    "threads": int(run["threads"]),
                    "warmup_seconds": int(run["warmup_seconds"]),
                    "sample_seconds": int(run["sample_seconds"]),
                    "window_seconds": float(run["window_seconds"]),
                    "sample_start_ms": int(run["sample_start_ms"]),
                    "sample_end_ms": int(run["sample_end_ms"]),
                    "metrics": {
                        "chain": run["metrics"]["chain"],
                        "steps": run["metrics"]["steps"],
                    },
                    "aggregation": run["aggregation"],
                    "samples_file": str((label_dir / "samples.csv").relative_to(evidence_root))
                    if (label_dir / "samples.csv").exists() else None,
                    "evidence_path": str(label_dir),
                }
                if int(run["threads"]) in (1, 2) and entry["calibration"] is None:
                    entry["calibration"] = record
                elif str(int(run["threads"])) in ("10", "30", "50"):
                    entry["tiers"][str(int(run["threads"]))] = record
        scenarios[scenario] = entry
    summary = {"scenarios": scenarios, "evidence_root": str(evidence_root)}
    output = output or (evidence_root / "summary.json")
    write_json(output, summary)
    return summary


def cmd_aggregate(args):
    summary = build_summary(Path(args.evidence).resolve(), Path(args.out).resolve() if args.out else None)
    print(json.dumps({"ok": True, "summary": str(Path(args.out).resolve()
                                                  if args.out else Path(args.evidence).resolve() / "summary.json"),
                      "scenarios": {k: {"calibration": bool(v["calibration"]),
                                        "tiers": sorted(v["tiers"])}
                                    for k, v in summary["scenarios"].items()}},
                     ensure_ascii=False, indent=2))


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("run")
    p.add_argument("--run", required=True, help="统一 GUI 运行目录（含 env.json/state.json）")
    p.add_argument("--scenario", required=True, choices=SCENARIOS)
    p.add_argument("--threads", type=int, required=True)
    p.add_argument("--warmup-seconds", type=int, default=DEFAULT_WARMUP_SECONDS)
    p.add_argument("--sample-seconds", type=int, default=DEFAULT_SAMPLE_SECONDS)
    p.add_argument("--label")
    p.add_argument("--business-date")
    p.add_argument("--jmeter")
    p.add_argument("--calendar-capture")
    p.add_argument("--pace-ms", default="1000")
    p.add_argument("--iterations", type=int, choices=(0, 1), default=0, help="1 runs one business chain per thread")
    p.add_argument("--evidence-dir")
    p.set_defaults(func=run_single)
    p = sub.add_parser("aggregate")
    p.add_argument("--evidence", required=True)
    p.add_argument("--out")
    p.set_defaults(func=cmd_aggregate)
    args = parser.parse_args()
    try:
        args.func(args)
    except (ValidationError, RuntimeError) as ex:
        print(json.dumps({"ok": False, "error": str(ex)}, ensure_ascii=False, indent=2))
        raise SystemExit(2)


if __name__ == "__main__":
    main()
