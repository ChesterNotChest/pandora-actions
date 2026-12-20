"""业务链压测结果、日历录制清单、日志键池与共享夹具的机械检查。"""
from __future__ import annotations

import argparse
import csv
import json
import math
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from validate import (
    DEFAULT_SAMPLE_SECONDS,
    DEFAULT_WARMUP_SECONDS,
    SCENARIOS,
    TIER_REQUIREMENTS,
    ValidationError,
    load_value,
    validate_jmeter_props,
    validate_journal_pool,
    validate_manifest_core,
    validate_session,
    verify_runner_rejections,
)


def _require(ok, message):
    if not ok:
        raise ValidationError(message)


def _read_csv(path):
    with Path(path).open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def _samples_rows(samples):
    if samples is None:
        return []
    if isinstance(samples, (str, Path)):
        path = Path(samples)
        if path.exists() and path.suffix.lower() == ".csv":
            return _read_csv(path)
    loaded = load_value(samples)
    if isinstance(loaded, list):
        return loaded
    if isinstance(loaded, dict):
        for key in ("rows", "samples", "items"):
            if isinstance(loaded.get(key), list):
                return loaded[key]
        return []
    _require(False, "样本格式无效：需要 CSV/JSON 路径或行列表")
    return []


def _to_int(value, default=0):
    try:
        return int(float(value))
    except (TypeError, ValueError):
        return default


def _to_float(value, default=0.0):
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def _to_bool(value):
    if isinstance(value, bool):
        return value
    return str(value).strip().lower() in ("1", "true", "yes", "y", "ok", "success")


def _check_no_secrets(value, path="capture"):
    sensitive = ("authorization", "cookie", "password", "token", "refresh_token",
                 "access_token", "sessionid", "secret")
    if isinstance(value, dict):
        for key, item in value.items():
            lowered = str(key).lower()
            if lowered in sensitive or any(s in lowered for s in ("password", "token", "authorization", "cookie")):
                _require(item in (None, "", "<redacted>", "REDACTED", "[redacted]"),
                         f"录制清单包含未脱敏字段 {path}.{key}")
            _check_no_secrets(item, f"{path}.{key}")
    elif isinstance(value, list):
        for idx, item in enumerate(value):
            _check_no_secrets(item, f"{path}[{idx}]")
    elif isinstance(value, str):
        lowered = value.lower()
        _require("bearer " not in lowered and "password=" not in lowered and "token=" not in lowered,
                 f"录制清单包含可复用凭据文本: {path}")


def _check_calendar_capture_object(capture, jmx=None, flow=None):
    _require(isinstance(capture, dict), "日历录制清单必须是 JSON 对象")
    _require(capture.get("recorded") is True or capture.get("status") == "recorded",
             "日历录制清单尚未完成: " + str(capture.get("blocking_reason") or "未在 Android 模拟器实际录制"))
    _require(capture.get("redacted") is True or capture.get("redactions_applied") is True,
             "日历录制清单未标记已脱敏")
    source = str(capture.get("source") or capture.get("device") or "")
    _require("android" in source.lower() or "emulator" in source.lower(),
             "日历录制来源必须注明本机 Android 模拟器")
    _check_no_secrets(capture)
    steps = capture.get("steps")
    _require(isinstance(steps, list) and steps, "日历录制清单缺少操作步骤")
    requests = []
    local_switches = []
    views = set()
    saw_default_month = False
    saw_actual_week_entry = False
    saw_actual_day_entry = False
    saw_detail = False
    orders = []
    for index, step in enumerate(steps):
        _require(isinstance(step, dict), f"录制步骤 {index} 格式无效")
        order = step.get("order", index + 1)
        orders.append(_to_int(order, index + 1))
        view = str(step.get("view") or "").lower()
        action = str(step.get("action") or "")
        local_only = bool(step.get("local_only"))
        request = step.get("request")
        if local_only:
            if view in ("week", "day"):
                views.add(view)
            if view == "week":
                saw_actual_week_entry = True
            elif view == "day":
                saw_actual_day_entry = True
            _require(request in (None, {}, {"none": True}),
                     f"本地切换步骤不应录制额外业务请求: {action}")
            local_switches.append({"order": order, "action": action, "view": view})
            continue
        _require(isinstance(request, dict), f"业务步骤 {action or index} 缺少实际请求")
        method = str(request.get("method") or "GET").upper()
        path = str(request.get("path") or "")
        params = request.get("params") or {}
        _require(method == "GET", f"日历回放只允许实际观察到的 GET 请求: {method} {path}")
        _require(path == "/api/tasks" or path.startswith("/api/tasks/"),
                 f"日历回放包含非日历业务请求: {method} {path}")
        if path.startswith("/api/tasks/"):
            _require(path.split("/")[-1].isdigit() or "{{task_id}}" in path
                     or "${task_id}" in path,
                     f"详情请求 ID 无效: {path}")
            saw_detail = True
            _require(view in ("", "day", "week", "detail"), "详情请求视图标记异常")
        else:
            _require(isinstance(params, dict), "日历列表请求参数格式无效")
            _require(str(params.get("associatedOnly")).lower() == "true",
                     "日历列表请求必须保留 associatedOnly=true")
            statuses = params.get("status")
            if isinstance(statuses, str):
                statuses = [statuses]
            _require(statuses and set(statuses) >= {"IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"},
                     "日历列表请求必须使用有效任务状态集合")
            _require("rangeStart" in params and "rangeEnd" in params,
                     "日历列表请求缺少 rangeStart/rangeEnd")
            views.add(view)
            if view == "month":
                if index == 0 or _to_int(order) == 1:
                    saw_default_month = True
            elif view == "week":
                saw_actual_week_entry = True
            elif view == "day":
                saw_actual_day_entry = True
        entry = {"order": order, "view": view, "action": action,
                 "method": method, "path": path, "params": params}
        requests.append(entry)
    _require(orders == sorted(orders) and len(orders) == len(set(orders)),
             "录制步骤顺序号必须递增且唯一")
    _require(saw_default_month, "录制清单缺少默认月视图读取")
    _require(saw_actual_week_entry, "录制清单缺少进入周视图的已观察步骤")
    _require(saw_actual_day_entry, "录制清单缺少进入日视图的已观察步骤")
    _require(saw_detail, "录制清单缺少打开任务详情的实际请求")
    # 回放必须只包含清单中的业务请求，且顺序固定。
    if flow is not None:
        if isinstance(flow, (str, Path)) and Path(flow).exists():
            flow_text = Path(flow).read_text(encoding="utf-8")
        else:
            flow_text = str(flow)
        _require("calendarCapture" in flow_text and "local_only" in flow_text,
                 "回放脚本未按录制清单区分业务请求与本地切换")
    if jmx is not None:
        root = ET.parse(jmx).getroot() if Path(jmx).exists() else ET.fromstring(str(jmx))
        names = {element.get("testname") for element in root.iter()}
        _require("task-calendar-browse" in names,
                 "JMX 缺少 task-calendar-browse 场景入口")
    return {
        "ok": True,
        "source": source,
        "request_count": len(requests),
        "local_switch_count": len(local_switches),
        "views": sorted(views),
        "requests": requests,
        "local_switches": local_switches,
    }


def check_calendar_capture(capture=None, jmx=None, flow=None):
    """校验 Android 模拟器实际录制的脱敏日历操作与请求清单。"""
    if capture is None:
        capture = Path(__file__).resolve().parent / "calendar-capture.json"
    loaded = load_value(capture)
    if isinstance(loaded, (str, Path)):
        _require(Path(loaded).exists(), f"日历录制清单不存在: {loaded}")
        loaded = json.loads(Path(loaded).read_text(encoding="utf-8"))
    return _check_calendar_capture_object(loaded, jmx=jmx, flow=flow)


def _row_alias(row, *names):
    for name in names:
        if name in row and row[name] not in (None, ""):
            return row[name]
    return ""


def check_journal_keys(samples, manifest, baseline=None, threads=None,
                       warmup_seconds=None, sample_seconds=None,
                       expected_business_date=None, db_rows=None,
                       window_metadata=None):
    """检查日志链样本的键池隔离、唯一创建、同键更新回读、限速与当日实际日志。"""
    manifest = validate_manifest_core(manifest, baseline=baseline,
                                      expected_business_date=expected_business_date)
    pool = manifest.get("journal_pool")
    _require(isinstance(pool, dict), "manifest 缺少 journal_pool")
    if threads is None:
        threads = max(int(pool.get("threads", 0)), 1)
    if warmup_seconds is None:
        warmup_seconds = int(pool.get("warmup_seconds", DEFAULT_WARMUP_SECONDS))
    if sample_seconds is None:
        sample_seconds = int(pool.get("sample_seconds", DEFAULT_SAMPLE_SECONDS))
    pool = validate_journal_pool(manifest, baseline=baseline, threads=threads,
                                 warmup_seconds=warmup_seconds,
                                 sample_seconds=sample_seconds,
                                 expected_business_date=expected_business_date)
    day = str(manifest["day"])
    manifest_keys = {}
    for window_name, window in pool["windows"].items():
        for entry in window["keys"]:
            manifest_keys[(window_name, int(entry["thread"]), int(entry["iteration"]))] = entry
    rows = _samples_rows(samples)
    _require(rows, "日志链样本为空")
    journal_rows = [r for r in rows
                    if not _row_alias(r, "scenario", "场景") or
                    _row_alias(r, "scenario", "场景") == "journal-write"]
    _require(journal_rows, "没有 journal-write 样本")
    rounds = defaultdict(dict)
    chain_rows = []
    creaters = []
    for raw in journal_rows:
        window = str(_row_alias(raw, "window", "窗口")).strip().lower()
        _require(window in ("warmup", "sample"), f"日志样本窗口无效: {window}")
        thread = _to_int(_row_alias(raw, "thread", "线程"), -1)
        _require(0 <= thread < int(threads), f"日志样本线程号越界: {thread}")
        sample_type = str(_row_alias(raw, "sample_type", "type") or "step").lower()
        step = str(_row_alias(raw, "step", "operation", "label") or "").lower()
        if sample_type in ("chain", "whole") or step == "chain":
            chain_rows.append(raw)
            continue
        if step == "journal-create":
            key_name = "create"
        elif step in ("journal-update", "journal-update-daily"):
            key_name = "update"
        elif step in ("journal-readback", "journal-read", "journal-get"):
            key_name = "readback"
        else:
            continue
        key_text = str(_row_alias(raw, "key", "key_id") or "")
        _require(key_text, f"{step} 缺少匿名键")
        try:
            parts = key_text.split(":")
            key_window, key_thread, key_iteration = parts[0], int(parts[1]), int(parts[2])
        except (IndexError, ValueError) as ex:
            raise ValidationError(f"匿名键格式无效: {key_text}") from ex
        _require(key_window == window and key_thread == thread,
                 f"匿名键与样本窗口/线程不一致: {key_text}")
        success_text = str(_row_alias(raw, "success", "成功") or "1").strip().lower()
        error_text = str(_row_alias(raw, "error", "错误") or "").strip()
        _require(success_text in ("1", "true", "yes") and not error_text,
                 f"{step} 样本失败: {key_text} {error_text}")
        _require(_to_int(_row_alias(raw, "code", "status_code"), 0) == 200,
                 f"{step} HTTP 状态非 200: {key_text}")
        user_id = _to_int(_row_alias(raw, "user_id", "uid"), 0)
        business_date = str(_row_alias(raw, "business_date", "date") or "")
        manifest_entry = manifest_keys.get((key_window, key_thread, key_iteration))
        _require(manifest_entry is not None,
                 f"日志键不在 manifest 键池中: {key_text}")
        _require(int(manifest_entry["user_id"]) == user_id,
                 f"日志键账号与 manifest 不一致: {key_text}")
        _require(business_date == day == str(manifest_entry["business_date"]),
                 f"日志键业务日期不一致: {key_text}")
        step_row = dict(raw)
        step_row["_window"] = window
        step_row["_thread"] = thread
        step_row["_iteration"] = key_iteration
        step_row["_key"] = key_text
        rounds[(window, thread, key_iteration)][key_name] = step_row
        if key_name == "create":
            creaters.append(step_row)
    _require(rounds, "日志链没有业务步骤样本")
    _require(creaters, "日志链没有创建步骤样本")
    created_keys = set()
    for key, ops in rounds.items():
        _require("create" in ops and "update" in ops and "readback" in ops,
                 f"日志键 {key} 未完整覆盖创建、更新、回读: {sorted(ops)}")
        _, thread, iteration = key
        window = key[0]
        per_thread = int(pool["keys_per_thread"][window])
        _require(0 <= iteration < per_thread,
                 f"日志键迭代超出窗口容量（键池耗尽）: {key}")
        if key in created_keys:
            raise ValidationError(f"日志键重复创建: {key}")
        created_keys.add(key)
        create, update, readback = ops["create"], ops["update"], ops["readback"]
        create_id = _row_alias(create, "record_id", "journal_id", "resource_id")
        update_id = _row_alias(update, "record_id", "journal_id", "resource_id")
        read_id = _row_alias(readback, "record_id", "journal_id", "resource_id")
        _require(create_id and str(create_id) == str(update_id) == str(read_id),
                 f"日志创建、更新、回读未使用同一条记录: {key}")
        update_content = _row_alias(update, "content", "value")
        read_content = _row_alias(readback, "content", "value")
        create_content = _row_alias(create, "content", "value")
        if update_content or read_content:
            _require(update_content == read_content,
                     f"日志回读正文与本轮修改值不一致: {key}")
            if create_content:
                _require(update_content != create_content,
                         f"日志修改正文未发生变化: {key}")
    # 同一线程连续创建启动间隔（含采样窗口切换）必须 >= 60 秒。
    by_thread = defaultdict(list)
    for row in creaters:
        by_thread[row["_thread"]].append(row)
    for thread, items in by_thread.items():
        starts = sorted(_to_int(_row_alias(r, "started_ms", "start_ms"), 0) for r in items)
        for prev, cur in zip(starts, starts[1:]):
            _require(cur - prev >= 60000,
                     f"线程 {thread} 日志启动间隔 {cur - prev}ms 小于 60000ms")
    # 预热与采样键池互斥（manifest 层已检查，再按实际使用集合核对）。
    warmup_keys = {r["_key"] for r in creaters if r["_window"] == "warmup"}
    sample_keys = {r["_key"] for r in creaters if r["_window"] == "sample"}
    _require(not (warmup_keys & sample_keys),
             f"预热和采样使用了同一日志键: {sorted(warmup_keys & sample_keys)[:5]}")
    _require(len(created_keys) == len(creaters), "存在重复日志创建记录")
    # 样本若标记了窗口切换/业务日期，必须与 manifest 一致。
    for row in journal_rows:
        date_value = _row_alias(row, "business_date", "date")
        if date_value:
            _require(str(date_value) == day, f"日志样本出现跨业务日: {date_value}")
    if window_metadata is not None:
        meta = load_value(window_metadata)
        _require(isinstance(meta, dict), "混合窗口元数据格式无效")
        run_start = _to_int(meta.get("run_start"), 0)
        warmup_end = _to_int(meta.get("warmup_end"), 0)
        formal_end = _to_int(meta.get("formal_end"), 0)
        _require(run_start > 0 and warmup_end > run_start and formal_end > warmup_end,
                 "混合窗口元数据时间边界无效")
        for row in creaters:
            window = row["_window"]
            started_ms = _to_int(_row_alias(row, "started_ms", "start_ms"), 0)
            phase_start = run_start if window == "warmup" else warmup_end
            phase_end = warmup_end if window == "warmup" else formal_end
            _require(phase_start <= started_ms <= phase_end,
                     f"日志创建时间不在对应公共窗口: {row['_key']} {started_ms}")
            expected_bucket = (started_ms - phase_start) // 60000
            _require(int(row["_iteration"]) == int(expected_bucket),
                     f"日志键迭代号与窗口 60 秒桶不一致: {row['_key']} != {expected_bucket}")
    db_created = None
    if db_rows is not None:
        rows_value = _samples_rows(db_rows) if not isinstance(db_rows, dict) else (
            db_rows.get("rows") or db_rows.get("journals") or [])
        expected_users = {int(r["user_id"]) for r in creaters}
        db_map = {}
        for row in rows_value:
            uid = _to_int(_row_alias(row, "creator_id", "user_id"), 0)
            if uid:
                db_map.setdefault(uid, row)
        _require(expected_users.issubset(set(db_map)),
                 f"数据库缺少本轮创建的日志: 缺 {len(expected_users - set(db_map))} 个账号")
        for row in creaters:
            uid = int(row["user_id"])
            db_row = db_map.get(uid)
            _require(db_row is not None, f"数据库未找到账号 {uid} 的新日志")
            db_day = str(_row_alias(db_row, "business_date", "date") or "")
            _require(db_day == day, f"账号 {uid} 的数据库日志业务日期不一致")
            db_id = _row_alias(db_row, "journal_id", "id", "record_id")
            row_id = _row_alias(row, "record_id", "journal_id", "resource_id")
            if db_id and row_id:
                _require(str(db_id) == str(row_id),
                         f"账号 {uid} 数据库日志主键与样本不一致")
        db_created = len(db_map)
    return {
        "ok": True,
        "round_count": len(rounds),
        "create_count": len(creaters),
        "warmup_keys": len(warmup_keys),
        "sample_keys": len(sample_keys),
        "threads": int(threads),
        "db_created": db_created,
    }


def _metric_validate(name, metric, require_positive=True):
    _require(isinstance(metric, dict), f"指标 {name} 缺失")
    for field in ("p95_ms", "throughput_per_s", "error_rate"):
        _require(field in metric, f"指标 {name} 缺少 {field}")
    count = _to_int(metric.get("count"), 0)
    if require_positive:
        _require(count > 0, f"指标 {name} 样本数为 0")
    _require(_to_float(metric.get("p95_ms"), -1) >= 0, f"指标 {name} P95 非法")
    _require(_to_float(metric.get("throughput_per_s"), -1) >= 0, f"指标 {name} 吞吐非法")
    err = _to_float(metric.get("error_rate"), -1)
    _require(0.0 <= err <= 1.0, f"指标 {name} 错误率非法: {err}")
    return metric


def _percentile(values, pct):
    data = sorted(values)
    if not data:
        return 0.0
    index = max(0, math.ceil(pct / 100.0 * len(data)) - 1)
    return float(data[index])


def _verify_samples_metrics(tier, scenario, label):
    sample_file = tier.get("samples_file") or tier.get("samples")
    if not sample_file:
        return None
    path = Path(sample_file)
    if not path.is_absolute():
        path = Path(tier.get("_base_dir", ".")) / path
    if not path.exists():
        return None
    rows = _read_csv(path)
    chain_rows = [r for r in rows
                  if str(r.get("scenario", scenario)) == scenario
                  and str(r.get("window", "")) == "sample"
                  and str(r.get("sample_type", "step")).lower() in ("chain", "whole")
                  and _to_bool(r.get("success", "1")) in (True,)]
    if not chain_rows:
        return None
    elapsed = [_to_float(r.get("elapsed_ms"), 0) for r in chain_rows]
    threads = {int(r["thread"]) for r in chain_rows if str(r.get("thread", "")).isdigit()}
    start = min(_to_int(r.get("started_ms", r.get("ended_ms")), 0) for r in chain_rows)
    end = max(_to_int(r.get("ended_ms", r.get("started_ms")), 0) for r in chain_rows)
    success = sum(1 for r in rows if str(r.get("scenario", scenario)) == scenario
                  and str(r.get("window", "")) == "sample" and _to_bool(r.get("success", "1")))
    sample_total = sum(1 for r in rows if str(r.get("scenario", scenario)) == scenario
                       and str(r.get("window", "")) == "sample")
    return {
        "count": len(chain_rows),
        "p95_ms": _percentile(elapsed, 95),
        "threads": len(threads),
        "start_ms": start,
        "end_ms": end,
        "window_ms": max(0, end - start),
        "error_rate": 0.0 if sample_total == 0 else max(0.0, 1.0 - success / sample_total),
    }


def check_run_report(report):
    """校验六个场景均具备 1～2 用户校准与 10/30/50 独立采样结果。"""
    loaded = None
    base_dir = None
    if isinstance(report, (str, Path)):
        path = Path(report)
        if path.is_dir():
            path = path / "summary.json"
        _require(path.exists(), f"运行报告不存在: {report}")
        base_dir = path.parent
        loaded = json.loads(path.read_text(encoding="utf-8"))
    else:
        loaded = load_value(report)
        base_dir = loaded.get("_base_dir") if isinstance(loaded, dict) else None
    _require(isinstance(loaded, dict), "运行报告格式无效")
    scenarios = loaded.get("scenarios")
    _require(isinstance(scenarios, dict), "运行报告缺少 scenarios")
    for scenario in SCENARIOS:
        _require(scenario in scenarios, f"运行报告缺少场景: {scenario}")
        entry = scenarios[scenario]
        _require(isinstance(entry, dict), f"场景 {scenario} 结构无效")
        calibration = entry.get("calibration")
        _require(isinstance(calibration, dict), f"场景 {scenario} 缺少校准记录")
        cal_threads = _to_int(calibration.get("threads"), 0)
        _require(cal_threads in (1, 2), f"场景 {scenario} 校准线程数应为 1 或 2，实际 {cal_threads}")
        _require(isinstance(calibration.get("metrics"), dict) and
                 calibration["metrics"].get("chain"),
                 f"场景 {scenario} 校准缺少整链指标")
        _metric_validate(f"{scenario}.calibration.chain",
                         calibration["metrics"]["chain"], require_positive=False)
        tiers = entry.get("tiers")
        _require(isinstance(tiers, dict), f"场景 {scenario} 缺少分档结果")
        for tier_name in ("10", "30", "50"):
            _require(tier_name in tiers, f"场景 {scenario} 缺少 {tier_name} 并发档")
            tier = tiers[tier_name]
            _require(isinstance(tier, dict), f"{scenario}/{tier_name} 结构无效")
            actual_threads = _to_int(tier.get("threads"), 0)
            _require(actual_threads == int(tier_name),
                     f"{scenario}/{tier_name} 实际线程数不一致: {actual_threads}")
            warmup = _to_int(tier.get("warmup_seconds"), 0)
            sample = _to_int(tier.get("sample_seconds"), 0)
            _require(warmup > 0 and sample > 0, f"{scenario}/{tier_name} 采样窗口缺失")
            start_ms = _to_int(tier.get("sample_start_ms"), 0)
            end_ms = _to_int(tier.get("sample_end_ms"), 0)
            _require(start_ms > 0 and end_ms > start_ms,
                     f"{scenario}/{tier_name} 实际采样窗口缺失")
            actual_window_ms = end_ms - start_ms
            _require(actual_window_ms >= sample * 1000 * 0.9,
                     f"{scenario}/{tier_name} 实际采样窗口不足: {actual_window_ms}ms")
            metrics = tier.get("metrics")
            _require(isinstance(metrics, dict), f"{scenario}/{tier_name} 缺少 metrics")
            chain = _metric_validate(f"{scenario}/{tier_name}.chain",
                                     metrics.get("chain"))
            steps = metrics.get("steps")
            _require(isinstance(steps, dict) and steps,
                     f"{scenario}/{tier_name} 缺少分步骤指标")
            for step_name, metric in steps.items():
                _metric_validate(f"{scenario}/{tier_name}.{step_name}", metric)
            aggregation = tier.get("aggregation") or loaded.get("aggregation") or {}
            _require(aggregation.get("chain_metric_excludes_step_samples") is True,
                     f"{scenario}/{tier_name} 未声明整链指标不重复计入步骤样本")
            _require(aggregation.get("step_metric_separate") is True,
                     f"{scenario}/{tier_name} 未声明分步骤指标独立")
            _require(aggregation.get("no_double_count") is True,
                     f"{scenario}/{tier_name} 未通过无重复累计校验")
            window_seconds = _to_float(tier.get("window_seconds"),
                                       actual_window_ms / 1000.0)
            throughput = _to_float(chain.get("throughput_per_s"), 0)
            chain_count = _to_int(chain.get("count"), 0)
            if window_seconds > 0 and chain_count > 0:
                expected_tp = chain_count / window_seconds
                _require(abs(throughput - expected_tp) <= max(0.5, expected_tp * 0.15),
                         f"{scenario}/{tier_name} 整链吞吐与整链样本数不一致: "
                         f"{throughput} vs {expected_tp}")
            step_total = sum(_to_int(m.get("count"), 0) for m in steps.values())
            if step_total > chain_count and throughput > 0 and window_seconds > 0:
                _require(throughput < (chain_count + step_total) / window_seconds * 0.999,
                         f"{scenario}/{tier_name} 整链吞吐疑似重复计入步骤样本")
            recomputed = _verify_samples_metrics({**tier, "_base_dir": base_dir},
                                                 scenario, tier_name)
            if recomputed is not None:
                _require(recomputed["count"] == chain_count,
                         f"{scenario}/{tier_name} 报告整链样本数与样本文不一致")
                _require(recomputed["threads"] == actual_threads,
                         f"{scenario}/{tier_name} 样本实际线程数与报告不一致")
                _require(abs(recomputed["p95_ms"] - _to_float(chain.get("p95_ms"), 0)) <=
                         max(1.0, recomputed["p95_ms"] * 0.05),
                         f"{scenario}/{tier_name} 报告 P95 与样本重算不一致")
    return {"ok": True, "scenarios": len(SCENARIOS), "tiers": [10, 30, 50]}


def _mixed_jtl_rows(path):
    p = Path(path)
    _require(p.exists(), f"混合 JTL 不存在: {p}")
    with p.open(encoding="utf-8", newline="") as stream:
        reader = csv.DictReader(stream)
        fields = set(reader.fieldnames or [])
        for field in ("timeStamp", "elapsed", "label", "success"):
            _require(field in fields, f"混合 JTL 缺少列 {field}: {p}")
        return list(reader)


def _mixed_phase_metrics(rows, phase_start, phase_end, window_seconds):
    chain = [r for r in rows if str(r.get("label", "")).startswith("business-chain:")]
    steps = [r for r in rows if str(r.get("label", "")).startswith("business-step:")]
    _require(all(str(r.get("label", "")).startswith(("business-chain:", "business-step:"))
                 for r in rows),
             "混合 JTL 出现非业务链/步骤样本（准备或会话不应进入业务 JTL）")
    for row in rows:
        ts = _to_int(row.get("timeStamp"), 0)
        elapsed = _to_int(row.get("elapsed"), -1)
        _require(ts > 0 and elapsed >= 0, "混合 JTL 样本时间戳或耗时无效")
        _require(ts >= phase_start,
                 f"混合 JTL 样本起始时间早于公共窗口: {ts} < {phase_start}")
        label = str(row.get("label", ""))
        if label.startswith("business-chain:"):
            _require(ts <= phase_end,
                     f"混合整链样本起始时间晚于阶段边界: {ts} > {phase_end}")
            scenario = label.split(":", 1)[1]
            _require(scenario in SCENARIOS, f"未知混合整链标签: {label}")
        else:
            parts = label.split(":", 2)
            _require(len(parts) == 3 and parts[1] in SCENARIOS and parts[2],
                     f"混合步骤标签格式无效: {label}")
    def summarize(selected):
        count = len(selected)
        if count == 0:
            return {"count": 0, "success_count": 0, "error_count": 0,
                    "error_rate": 0.0, "p95_ms": 0.0,
                    "throughput_per_s": 0.0}
        success = sum(1 for r in selected if _to_bool(r.get("success")))
        elapsed = [_to_float(r.get("elapsed"), 0.0) for r in selected]
        return {
            "count": count,
            "success_count": success,
            "error_count": count - success,
            "error_rate": round((count - success) / count, 6),
            "p95_ms": _percentile(elapsed, 95),
            "throughput_per_s": round(count / float(window_seconds), 3)
            if window_seconds > 0 else 0.0,
        }
    chain_metrics = summarize(chain)
    step_groups = defaultdict(list)
    for row in steps:
        _, scenario, step = str(row.get("label", "")).split(":", 2)
        step_groups[f"{scenario}:{step}"].append(row)
    steps_metrics = {name: summarize(group) for name, group in sorted(step_groups.items())}
    return chain_metrics, steps_metrics


def check_mixed_native(evidence, tiers=None):
    """校验混合档原生分阶段 JTL、公共窗口、整链/步骤分离统计与日志桶。"""
    if isinstance(evidence, (str, Path)):
        path = Path(evidence)
        if path.is_dir() and ((path / "business-flows").is_dir() or (path / "business").is_dir()):
            root = path
            business_root = root / "business-flows" if (root / "business-flows").is_dir() else root / "business"
            if tiers is None:
                tier_list = [t for t in (10, 30, 50, 100, 200)
                             if (business_root / str(t)).exists()]
            else:
                tier_list = [int(t) for t in tiers]
            _require(tier_list, "未找到混合档目录")
            built = {"tiers": {}}
            for tier in tier_list:
                tier_dir = business_root / str(tier)
                state_dir = tier_dir / "state"
                capture_dir = tier_dir / "capture"
                window_path = state_dir / f"business-mixed-{tier}-window.json"
                _require(window_path.exists(), f"缺少混合窗口元数据: {window_path}")
                window = json.loads(window_path.read_text(encoding="utf-8"))
                built["tiers"][str(tier)] = {
                    "threads": int(window.get("threads") or tier),
                    "warmup_seconds": int(window["warmup_seconds"]),
                    "sample_seconds": int(window["sample_seconds"]),
                    "window": window,
                    "warmup_jtl": str(root / f"business-{tier}-warmup.jtl"),
                    "formal_jtl": str(root / f"business-{tier}-formal.jtl"),
                    "capture_dir": str(capture_dir),
                    "manifest": str(tier_dir / "manifest.json")
                    if (tier_dir / "manifest.json").exists() else None,
                    "baseline": str(tier_dir / "baseline.json")
                    if (tier_dir / "baseline.json").exists() else None,
                }
            loaded = built
        elif path.exists() and path.suffix.lower() == ".json":
            loaded = json.loads(path.read_text(encoding="utf-8"))
        else:
            _require(False, f"混合证据路径无效: {evidence}")
    else:
        loaded = load_value(evidence)
    _require(isinstance(loaded, dict) and isinstance(loaded.get("tiers"), dict),
             "混合证据缺少 tiers")
    tier_items = loaded["tiers"]
    if tiers is not None:
        wanted = [str(int(t)) for t in tiers]
        tier_items = {k: v for k, v in tier_items.items() if str(k) in wanted}
        for key in wanted:
            _require(key in tier_items, f"混合证据缺少档位: {key}")
    _require(tier_items, "混合证据没有可检查档位")
    results = {}
    for tier_key, entry in sorted(tier_items.items(), key=lambda kv: int(kv[0])):
        tier = int(tier_key)
        threads = int(entry.get("threads") or tier)
        warmup_seconds = int(entry.get("warmup_seconds", 0))
        sample_seconds = int(entry.get("sample_seconds", 0))
        _require(threads == tier and warmup_seconds > 0 and sample_seconds > 0,
                 f"混合档位参数无效: {tier}")
        window = load_value(entry.get("window"))
        _require(isinstance(window, dict), f"混合档 {tier} 缺少窗口元数据")
        run_start = _to_int(window.get("run_start"), 0)
        warmup_end = _to_int(window.get("warmup_end"), 0)
        formal_end = _to_int(window.get("formal_end"), 0)
        _require(run_start > 0 and warmup_end == run_start + warmup_seconds * 1000
                 and formal_end == warmup_end + sample_seconds * 1000,
                 f"混合档 {tier} 共享窗口边界不一致")
        ready = window.get("ready")
        _require(isinstance(ready, list) and len(ready) == threads,
                 f"混合档 {tier} 就绪记录数量不等于目标线程数")
        seen_threads = set()
        for meta in ready:
            _require(isinstance(meta, dict), f"混合档 {tier} 就绪记录格式无效")
            thread = _to_int(meta.get("thread"), -1)
            ready_ms = _to_int(meta.get("ready_ms"), 0)
            _require(0 <= thread < threads and thread not in seen_threads,
                     f"混合档 {tier} 就绪线程号无效或重复: {thread}")
            seen_threads.add(thread)
            _require(ready_ms > 0 and ready_ms <= run_start,
                     f"混合档 {tier} 线程 {thread} 未在共享窗口开始前完成初始化")
        warmup_rows = _mixed_jtl_rows(entry["warmup_jtl"])
        formal_rows = _mixed_jtl_rows(entry["formal_jtl"])
        warmup_chain, warmup_steps = _mixed_phase_metrics(
            warmup_rows, run_start, warmup_end, warmup_seconds)
        formal_chain, formal_steps = _mixed_phase_metrics(
            formal_rows, warmup_end, formal_end, sample_seconds)
        _require(warmup_chain["count"] > 0, f"混合档 {tier} 预热窗口没有整链样本")
        _require(formal_chain["count"] > 0, f"混合档 {tier} 正式窗口没有整链样本")
        _require(sum(m["count"] for m in formal_steps.values()) > 0,
                 f"混合档 {tier} 正式窗口没有步骤子结果")
        journal_checked = False
        capture_dir = entry.get("capture_dir")
        if capture_dir and Path(capture_dir).is_dir():
            journal_rows = []
            for sample_file in sorted(Path(capture_dir).glob("samples-mixed-*.csv")):
                journal_rows.extend(r for r in _read_csv(sample_file)
                                    if str(r.get("scenario")) == "journal-write")
            if journal_rows:
                manifest_path = entry.get("manifest")
                _require(manifest_path and Path(manifest_path).exists(),
                         f"混合档 {tier} 缺少 manifest，无法检查日志桶")
                manifest = json.loads(Path(manifest_path).read_text(encoding="utf-8"))
                baseline_path = entry.get("baseline")
                baseline = (json.loads(Path(baseline_path).read_text(encoding="utf-8"))
                            if baseline_path and Path(baseline_path).exists() else None)
                day = str(manifest.get("day"))
                check_journal_keys(
                    journal_rows, manifest, baseline=baseline, threads=threads,
                    warmup_seconds=warmup_seconds, sample_seconds=sample_seconds,
                    expected_business_date=day, window_metadata=window)
                journal_checked = True
        results[str(tier)] = {
            "threads": threads,
            "warmup_seconds": warmup_seconds,
            "sample_seconds": sample_seconds,
            "run_start": run_start,
            "warmup_end": warmup_end,
            "formal_end": formal_end,
            "chain": formal_chain,
            "steps": formal_steps,
            "warmup_chain": warmup_chain,
            "warmup_steps": warmup_steps,
            "journal_checked": journal_checked,
            "total_throughput_uses_chain_only": True,
        }
    return {"ok": True, "tiers": results}


UNIFIED_TIERS = (10, 30, 50, 100, 200)
UNIFIED_FORMAL_DOMAINS = ("auth", "office", "runtime", "mysql", "business")


def _unified_jtl(path):
    with Path(path).open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        fields = set(reader.fieldnames or [])
        for field in ("timeStamp", "elapsed", "label", "success"):
            _require(field in fields, f"JTL 缺少列 {field}: {path}")
        rows = list(reader)
    failures = [r for r in rows
                if str(r.get("success", "")).strip().lower() not in ("true", "1")]
    return len(rows), failures


def check_unified_run(run_dir, tiers=None):
    """校验统一 CLI 运行结果：档位齐全、正式 JTL 有样本、准备成功且无断言失败。"""
    root = Path(run_dir)
    _require(root.is_dir(), f"运行目录不存在: {run_dir}")
    tier_list = [int(t) for t in (tiers or UNIFIED_TIERS)]
    failed_markers = sorted(str(p.relative_to(root)) for p in root.glob("*.failed"))
    _require(not failed_markers,
             "准备阶段失败标记存在: " + ", ".join(failed_markers))
    missing, empty, formal_failures = [], [], []
    total = 0
    for domain in UNIFIED_FORMAL_DOMAINS:
        for tier in tier_list:
            name = f"{domain}-{tier}-formal.jtl"
            path = root / name
            if not path.exists():
                missing.append(name)
                continue
            count, failures = _unified_jtl(path)
            if count == 0:
                empty.append(name)
            total += count
            if failures:
                formal_failures.append(f"{name}:{len(failures)}")
    _require(not missing, "正式 JTL 缺失或档位未完整执行: " + ", ".join(missing))
    _require(not empty, "正式 JTL 零样本: " + ", ".join(empty))
    all_failures = {}
    for path in sorted(root.glob("*.jtl")):
        count, failures = _unified_jtl(path)
        if failures:
            all_failures[path.name] = len(failures)
    _require(not formal_failures and not all_failures,
             "JTL 存在失败样本（业务断言或传输失败）: " +
             ", ".join(f"{k}:{v}" for k, v in sorted(all_failures.items())))
    return {"ok": True, "tiers": tier_list, "formal_samples": total,
            "formal_files": len(UNIFIED_FORMAL_DOMAINS) * len(tier_list)}


def check_shared_fixture(manifest=None, baseline=None, env=None, state=None,
                         jmeter_props=None, threads=None,
                         warmup_seconds=None, sample_seconds=None,
                         expected_business_date=None, verify_negative=True):
    """检查共享 GUI 会话、日志账号池容量、原业务基线保持与运行器拒绝路径。"""
    manifest = load_value(manifest)
    baseline = load_value(baseline)
    env = load_value(env)
    state = load_value(state)
    if env is not None:
        validate_session(env, state=state)
    if jmeter_props is not None:
        if env is None:
            env = {"baseUrl": "http://127.0.0.1:18080", "dbHost": "127.0.0.1",
                   "dbPort": 33306, "dbName": "runtime_test", "profile": "dev,loadtest"}
        validate_jmeter_props(jmeter_props, env, require_all=True)
    manifest = validate_manifest_core(manifest, baseline=baseline,
                                      expected_business_date=expected_business_date)
    pool = manifest.get("journal_pool")
    _require(isinstance(pool, dict), "manifest 缺少 journal_pool")
    pool_threads = int(pool.get("threads", 0))
    pool_warmup = int(pool.get("warmup_seconds", DEFAULT_WARMUP_SECONDS))
    pool_sample = int(pool.get("sample_seconds", DEFAULT_SAMPLE_SECONDS))
    if warmup_seconds is not None:
        _require(pool_warmup == int(warmup_seconds), "日志池预热窗口与要求不一致")
    if sample_seconds is not None:
        _require(pool_sample == int(sample_seconds), "日志池采样窗口与要求不一致")
    if warmup_seconds is None:
        warmup_seconds = pool_warmup
    if sample_seconds is None:
        sample_seconds = pool_sample
    checked_tiers = {}
    if threads is not None:
        check_tiers = (int(threads),)
    else:
        check_tiers = (10, 30, 50, 100, 200)
    for tier in check_tiers:
        need = tier * int(math.ceil(warmup_seconds / 60.0)) + \
            tier * int(math.ceil(sample_seconds / 60.0))
        tier_meta = (pool.get("tiers") or {}).get(str(tier))
        _require(isinstance(tier_meta, dict), f"manifest 缺少 {tier} 线程档容量记录")
        _require(int(tier_meta.get("total_required", -1)) == need,
                 f"{tier} 线程档所需容量应为 {need}，实际 {tier_meta.get('total_required')}")
        if warmup_seconds == DEFAULT_WARMUP_SECONDS and sample_seconds == DEFAULT_SAMPLE_SECONDS:
            _require(need == TIER_REQUIREMENTS[tier],
                     f"{tier} 线程档默认容量应满足 {TIER_REQUIREMENTS[tier]}")
        _require(tier_meta.get("satisfied") is True,
                 f"日志池未满足 {tier} 线程档 {need} 个新增账号容量")
        validate_journal_pool(manifest, baseline=baseline, threads=tier,
                              warmup_seconds=warmup_seconds,
                              sample_seconds=sample_seconds,
                              expected_business_date=expected_business_date)
        checked_tiers[str(tier)] = {
            "required": need,
            "satisfied": True,
            "warmup_keys": tier * int(math.ceil(warmup_seconds / 60.0)),
            "sample_keys": tier * int(math.ceil(sample_seconds / 60.0)),
        }
    _require(int(pool.get("account_count", 0)) >= pool_threads *
             (int(math.ceil(warmup_seconds / 60.0)) + int(math.ceil(sample_seconds / 60.0))),
             "日志池 account_count 与线程容量不一致")
    # 原业务基线保持：baseline.original 与当前顶层基线一致，且日志账号不混入原数组。
    original = baseline.get("original") if isinstance(baseline, dict) else None
    if isinstance(original, dict):
        for key, value in original.items():
            if key == "mysql":
                continue
            _require(baseline.get(key) == value,
                     f"baseline 原业务字段 {key} 被日志池播种改写")
    stats = (baseline or {}).get("journal_pool") if isinstance(baseline, dict) else None
    _require(isinstance(stats, dict), "baseline 缺少日志池统计")
    _require(int(stats.get("app_user_appended", -1)) == int(pool.get("account_count", -2)),
             "baseline 追加账号数与 manifest 不一致")
    _require(int(stats.get("app_user_total", -1)) == 202 + int(pool.get("account_count", 0)),
             "baseline 追加后 app_user 总数不一致")
    _require(int(stats.get("department_total", -1)) == 21,
             "baseline 追加后部门总数应为 21（20 原部门 + 1 专用部门）")
    _require(set(int(k) for k in manifest.get("accounts", {})).isdisjoint(
        set(int(x) for x in pool.get("added_user_ids", []))),
        "追加日志账号混入了原 accounts 数组")
    _require(int(pool.get("department", {}).get("dept_id", 0)) not in range(1, 21),
             "日志专用部门不应占用原 1～20 部门 ID")
    negative = None
    if verify_negative:
        if env is None:
            env = {"baseUrl": "http://127.0.0.1:18080", "dbHost": "127.0.0.1",
                   "dbPort": 33306, "dbName": "runtime_test", "profile": "dev,loadtest"}
        negative = verify_runner_rejections(
            env, state=state, manifest=manifest, baseline=baseline,
            threads=threads or min(50, max(10, pool_threads)),
            warmup_seconds=warmup_seconds, sample_seconds=sample_seconds)
    return {
        "ok": True,
        "tiers": checked_tiers,
        "journal_accounts": int(pool.get("account_count", 0)),
        "business_date": manifest.get("day"),
        "department": pool.get("department"),
        "negative_checks": negative,
    }


def main():
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("shared-fixture")
    p.add_argument("--manifest", required=True)
    p.add_argument("--baseline", required=True)
    p.add_argument("--env")
    p.add_argument("--state")
    p.add_argument("--jmeter-props")
    p.add_argument("--threads", type=int)
    p.add_argument("--warmup-seconds", type=int)
    p.add_argument("--sample-seconds", type=int)
    p.add_argument("--business-date")
    p.add_argument("--no-negative", action="store_true")
    p = sub.add_parser("journal-keys")
    p.add_argument("--samples", required=True)
    p.add_argument("--manifest", required=True)
    p.add_argument("--baseline")
    p.add_argument("--threads", type=int)
    p.add_argument("--warmup-seconds", type=int)
    p.add_argument("--sample-seconds", type=int)
    p.add_argument("--business-date")
    p = sub.add_parser("calendar-capture")
    p.add_argument("--capture")
    p.add_argument("--jmx")
    p.add_argument("--flow")
    p = sub.add_parser("run-report")
    p.add_argument("--report", required=True)
    p = sub.add_parser("mixed-native")
    p.add_argument("--evidence", required=True)
    p.add_argument("--tiers")
    p = sub.add_parser("unified-run")
    p.add_argument("--run", required=True)
    p.add_argument("--tiers")
    args = parser.parse_args()
    try:
        if args.command == "shared-fixture":
            result = check_shared_fixture(
                manifest=args.manifest, baseline=args.baseline, env=args.env,
                state=args.state, jmeter_props=args.jmeter_props,
                threads=args.threads, warmup_seconds=args.warmup_seconds,
                sample_seconds=args.sample_seconds,
                expected_business_date=args.business_date,
                verify_negative=not args.no_negative)
        elif args.command == "journal-keys":
            result = check_journal_keys(
                samples=args.samples, manifest=args.manifest,
                baseline=args.baseline, threads=args.threads,
                warmup_seconds=args.warmup_seconds,
                sample_seconds=args.sample_seconds,
                expected_business_date=args.business_date)
        elif args.command == "calendar-capture":
            result = check_calendar_capture(capture=args.capture, jmx=args.jmx,
                                            flow=args.flow)
        elif args.command == "mixed-native":
            tier_list = ([int(x) for x in args.tiers.split(",") if x.strip()]
                         if args.tiers else None)
            result = check_mixed_native(args.evidence, tiers=tier_list)
        elif args.command == "unified-run":
            tier_list = ([int(x) for x in args.tiers.split(",") if x.strip()]
                         if args.tiers else None)
            result = check_unified_run(args.run, tiers=tier_list)
        else:
            result = check_run_report(args.report)
    except ValidationError as ex:
        print(json.dumps({"ok": False, "error": str(ex)}, ensure_ascii=False, indent=2))
        raise SystemExit(1)
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
