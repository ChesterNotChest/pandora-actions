"""Aggregate published module A/B evidence and local facility sampling into
performance/report.md. Every row carries run ID, UTC window, instance and VU.
Missing facility channels are written as N/A with a reason."""
from __future__ import annotations

import csv
import json
import math
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUTH_EVIDENCE = ROOT / "performance" / "evidence" / "auth-tasks"
OFFICE_EVIDENCE = ROOT / "performance" / "evidence" / "office"


def rows(path: Path):
    if not path.exists():
        return []
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream))


def iso(ms):
    if ms in (None, ""):
        return "N/A"
    return datetime.fromtimestamp(int(ms) / 1000, tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def p95(values):
    if not values:
        return "N/A"
    ordered = sorted(values)
    return round(ordered[max(0, math.ceil(0.95 * len(ordered)) - 1)], 3)


def stats(group, fixed_seconds=None):
    if not group:
        return dict(n=0, seconds=0.0, avg_ms="N/A", p95_ms="N/A", rps="N/A",
                    ok200=0, ok304=0, other=0, errors=0, error_pct="N/A", error_types="")
    ends = [int(r["utc_ms"]) for r in group]
    starts = [int(r["utc_ms"]) - float(r["elapsed_ms"]) for r in group]
    seconds = max(0.001, (max(ends) - min(starts)) / 1000)
    values = [float(r["elapsed_ms"]) for r in group]
    errors = [r for r in group if r["error"]]
    codes = defaultdict(int)
    for r in group:
        codes[r["code"]] += 1
    types = defaultdict(int)
    for r in errors:
        types[r["error"].split(":")[0]] += 1
    return dict(n=len(group), seconds=round(seconds, 3),
                avg_ms=round(sum(values) / len(values), 3),
                p95_ms=p95(values), rps=round(len(group) / seconds, 3),
                ok200=codes.get("200", 0), ok304=codes.get("304", 0),
                other=sum(v for k, v in codes.items() if k not in ("200", "304")),
                errors=len(errors), error_pct=round(100.0 * len(errors) / len(group), 3),
                error_types=",".join(f"{k}={v}" for k, v in sorted(types.items())) or "无")


def facility_windows(tier: Path):
    samples_path = tier / "facility-samples.jsonl"
    digests_path = tier / "mysql-digests.csv"
    by_window = defaultdict(list)
    if samples_path.exists():
        for line in samples_path.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            try:
                item = json.loads(line)
            except Exception:
                continue
            by_window[item.get("window", "")].append(item)
    digests = defaultdict(list)
    for row in rows(digests_path):
        digests[row["window"]].append(row)
    result = {}
    windows = rows(tier / "windows.csv")
    for window_row in windows:
        window = window_row["window"]
        seq = sorted(by_window.get(window, []), key=lambda x: x.get("atMs", 0))
        metrics = {}
        if not seq:
            metrics["reason"] = "本窗口没有设施采样文件（旧运行或采集缺失）"
            result[window] = metrics
            result[window]["digests"] = digests.get(window, [])
            result[window]["row"] = window_row
            continue
        first, last = seq[0], seq[-1]
        jvm_first = first.get("jvm") or {}
        jvm_last = last.get("jvm") or {}
        heap_peak = None
        for sample in seq:
            heap = (sample.get("jvm") or {}).get("heap") or {}
            used = heap.get("used_B")
            if used is not None:
                heap_peak = used if heap_peak is None else max(heap_peak, used)
        heap_end = ((jvm_last.get("heap") or {}).get("used_B"))
        cpu_first = ((jvm_first.get("os") or {}).get("processCpuTimeNs"))
        cpu_last = ((jvm_last.get("os") or {}).get("processCpuTimeNs"))
        delta_ms = max(1, last.get("atMs", 0) - first.get("atMs", 0))
        cpu_pct = "N/A"
        if cpu_first is not None and cpu_last is not None:
            cpu_pct = round((cpu_last - cpu_first) / (delta_ms * 1e6) * 100, 3)
        system_loads = [(s.get("jvm") or {}).get("os", {}).get("systemCpuLoad") for s in seq]
        system_loads = [v for v in system_loads if isinstance(v, (int, float)) and v >= 0]
        host_pct = round(sum(system_loads) / len(system_loads) * 100, 3) if system_loads else "N/A"
        gc_first = jvm_first.get("gcCount")
        gc_last = jvm_last.get("gcCount")
        gc_time_first = jvm_first.get("gcTimeMs")
        gc_time_last = jvm_last.get("gcTimeMs")
        gc_delta = (gc_last - gc_first) if isinstance(gc_first, int) and isinstance(gc_last, int) else "N/A"
        gc_ms_delta = ((gc_time_last - gc_time_first)
                       if isinstance(gc_time_first, (int, float)) and isinstance(gc_time_last, (int, float))
                       else "N/A")
        tomcat_busy, tomcat_threads = None, None
        for sample in seq:
            for pool in ((sample.get("jvm") or {}).get("tomcatPools") or []):
                busy = pool.get("currentThreadsBusy")
                threads = pool.get("currentThreadCount")
                if isinstance(busy, (int, float)):
                    tomcat_busy = busy if tomcat_busy is None else max(tomcat_busy, busy)
                if isinstance(threads, (int, float)):
                    tomcat_threads = threads if tomcat_threads is None else max(tomcat_threads, threads)
        hikari_active, hikari_idle, hikari_pending, hikari_max = None, None, None, None
        hikari_names = set()
        for sample in seq:
            for pool in ((sample.get("jvm") or {}).get("hikari") or []):
                pool_name = pool.get("name")
                if isinstance(pool_name, str) and "type=PoolConfig" in pool_name:
                    continue
                if isinstance(pool_name, str):
                    hikari_names.add(pool_name)
                active = pool.get("ActiveConnections")
                idle = pool.get("IdleConnections")
                pending = pool.get("ThreadsAwaitingConnection")
                maximum = (pool.get("MaxConnections") or pool.get("MaximumPoolSize")
                           or pool.get("MaxPoolSize"))
                if isinstance(active, (int, float)):
                    hikari_active = active if hikari_active is None else max(hikari_active, active)
                if isinstance(idle, (int, float)):
                    hikari_idle = idle if hikari_idle is None else min(hikari_idle, idle)
                if isinstance(pending, (int, float)):
                    hikari_pending = pending if hikari_pending is None else max(hikari_pending, pending)
                if isinstance(maximum, (int, float)):
                    hikari_max = maximum if hikari_max is None else max(hikari_max, maximum)
        if hikari_active is None:
            metrics["hikari"] = "N/A"
            metrics["hikari_reason"] = "Hikari MBean 未返回连接池属性"
        else:
            metrics["hikari"] = dict(active=hikari_active, idle=hikari_idle,
                                     pending=hikari_pending,
                                     max=hikari_max if hikari_max is not None else "10(config)",
                                     names=",".join(sorted(hikari_names)))
        mysql_seq = [s.get("mysql") for s in seq if isinstance(s.get("mysql"), dict)
                     and "error" not in s.get("mysql", {})]
        status_first = mysql_seq[0] if mysql_seq else {}
        status_last = mysql_seq[-1] if mysql_seq else {}
        status_delta = {}
        for key in ("Innodb_row_lock_waits", "Innodb_row_lock_time", "Innodb_deadlocks",
                    "Questions", "Slow_queries", "Innodb_data_reads", "Innodb_data_writes",
                    "Innodb_log_waits", "Aborted_clients"):
            a, b = status_first.get(key), status_last.get(key)
            status_delta[key] = (b - a) if isinstance(a, int) and isinstance(b, int) else "N/A"
        lock_current_peak = None
        threads_peak = None
        for sample in mysql_seq:
            v = sample.get("Innodb_row_lock_current_waits")
            if isinstance(v, int):
                lock_current_peak = v if lock_current_peak is None else max(lock_current_peak, v)
            t = sample.get("Threads_connected")
            if isinstance(t, int):
                threads_peak = t if threads_peak is None else max(threads_peak, t)
        metrics.update(
            points=len(seq), process_cpu_pct=cpu_pct, host_cpu_pct=host_pct,
            heap_peak_B=heap_peak if heap_peak is not None else "N/A",
            heap_end_B=heap_end if heap_end is not None else "N/A",
            gc_count_delta=gc_delta, gc_pause_ms=gc_ms_delta,
            tomcat_busy_peak=tomcat_busy if tomcat_busy is not None else "N/A",
            tomcat_threads_peak=tomcat_threads if tomcat_threads is not None else "N/A",
            mysql_questions_delta=status_delta["Questions"],
            mysql_lock_waits_delta=status_delta["Innodb_row_lock_waits"],
            mysql_lock_time_ms_delta=status_delta["Innodb_row_lock_time"],
            mysql_deadlocks_delta=status_delta["Innodb_deadlocks"],
            mysql_lock_current_peak=lock_current_peak if lock_current_peak is not None else "N/A",
            mysql_threads_peak=threads_peak if threads_peak is not None else "N/A",
            mysql_reads_delta=status_delta["Innodb_data_reads"],
            mysql_writes_delta=status_delta["Innodb_data_writes"],
            source="app /__loadtest/metrics MBean 快照每 5 秒；MySQL SHOW GLOBAL STATUS 每 5 秒；"
                   "performance_schema.events_statements_summary_by_digest 起止差值",
        )
        result[window] = metrics
        result[window]["digests"] = digests.get(window, [])
        result[window]["row"] = window_row
    return result


def collect():
    runs = []
    auth_text = AUTH_EVIDENCE / "runs.txt"
    if auth_text.exists():
        names = [l.strip() for l in auth_text.read_text(encoding="utf-8").splitlines() if l.strip()]
        for index, name in enumerate(names):
            run = AUTH_EVIDENCE / name
            version = (run / "version.txt").read_text(encoding="utf-8").strip() if (run / "version.txt").exists() else "N/A"
            for tier in sorted([p for p in run.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                               key=lambda p: int(p.name)):
                runs.append(dict(run_id=name, version=version, module="auth-tasks",
                                 scenario="auth-calibration" if index == 0 else "auth-tasks",
                                 vu=int(tier.name), path=tier))
    old_text = OFFICE_EVIDENCE / "runs.txt"
    if old_text.exists():
        names = [l.strip() for l in old_text.read_text(encoding="utf-8").splitlines() if l.strip()]
        for index, name in enumerate(names):
            run = OFFICE_EVIDENCE / name
            version = (run / "version.txt").read_text(encoding="utf-8").strip() if (run / "version.txt").exists() else "N/A"
            for tier in sorted([p for p in run.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                               key=lambda p: int(p.name)):
                runs.append(dict(run_id=name, version=version, module="office-journal",
                                 scenario="journal-calibration" if index == 0 else "journal",
                                 vu=int(tier.name), path=tier))
    new_text = OFFICE_EVIDENCE / "notification-runs.txt"
    if new_text.exists():
        names = [l.strip() for l in new_text.read_text(encoding="utf-8").splitlines() if l.strip()]
        for index, name in enumerate(names):
            run = OFFICE_EVIDENCE / name
            version = (run / "version.txt").read_text(encoding="utf-8").strip() if (run / "version.txt").exists() else "N/A"
            for scenario in ("notification", "mixed"):
                base = run / scenario
                if not base.exists():
                    continue
                label = f"{scenario}-calibration" if index == 0 else scenario
                for tier in sorted([p for p in base.iterdir() if p.is_dir() and (p / "samples.csv").exists()],
                                   key=lambda p: int(p.name)):
                    runs.append(dict(run_id=name, version=version, module="office",
                                     scenario=label, vu=int(tier.name), path=tier))
    return runs


def main():
    runs = collect()
    lines = ["# Pandora 后端性能测试报告（本机隔离基线）", ""]
    lines.append("本报告只汇总同一 run ID、同一 UTC 窗口和同一场景标签下的业务样本与设施采样。"
                 "测试环境为本机隔离 MySQL 9.3、JDK 17 应用单实例、JMeter 5.6.3 与本机推送替身，"
                 "所有组件同机运行，容量结果仅代表本机基线；旧日志运行与旧 2 人校准没有设施采集，"
                 "不与其它窗口的设施数据关联，缺口按 N/A 和原因保留。")
    if runs:
        versions = sorted({r["version"] for r in runs})
        lines.append("采集版本：" + "、".join(f"`{v}`" for v in versions) + "。")
    lines.append("数据源：auth-tasks（`performance/evidence/auth-tasks`）、日志既有证据及新版通知/混合"
                 "（`performance/evidence/office`）；本机设施采样包含 MySQL `performance_schema` digest、"
                 "`SHOW GLOBAL STATUS`、应用本地 `loadtest` profile 的 JVM/GC/Tomcat/Hikari MBean 快照。")
    lines.append("## 窗口关联总表（同 run ID / UTC 窗口 / 标签）")
    metric_rows = []
    sql_rows = []
    facility_rows = []
    for run in runs:
        tier = run["path"]
        samples = rows(tier / "samples.csv")
        windows = {r["window"]: r for r in rows(tier / "windows.csv")}
        facilities = facility_windows(tier)
        # Auth legacy / new windows and office windows; only report windows present in samples.
        by_window = defaultdict(list)
        for row in samples:
            if row["label"] == "session-setup":
                continue
            if row["window"] == "warmup":
                continue
            by_window[row["window"]].append(row)
        for window, group in sorted(by_window.items()):
            wrow = windows.get(window, {})
            start_ms = int(wrow.get("start_ms") or min(int(r["utc_ms"]) for r in group))
            end_ms = int(wrow.get("end_ms") or max(int(r["utc_ms"]) for r in group))
            win_seconds = float(wrow.get("duration_s") or 0) or None
            fac = facilities.get(window, {})
            overall = stats(group, win_seconds)
            metric_rows.append(dict(
                run=run["run_id"], module=run["module"], scenario=run["scenario"], vu=run["vu"],
                window=window, label="OVERALL", start=iso(start_ms), end=iso(end_ms),
                seconds=overall["seconds"], n=overall["n"], ok200=overall["ok200"],
                ok304=overall["ok304"], avg_ms=overall["avg_ms"], p95_ms=overall["p95_ms"],
                rps=overall["rps"], errors=overall["errors"],
                error_pct=overall["error_pct"]))
            by_label = defaultdict(list)
            for row in group:
                label = row["label"]
                if row.get("role") in ("founder", "read-probe"):
                    label = f"{label}[{row['role']}]"
                by_label[label].append(row)
            for label, items in sorted(by_label.items()):
                st = stats(items, win_seconds)
                metric_rows.append(dict(
                    run=run["run_id"], module=run["module"], scenario=run["scenario"], vu=run["vu"],
                    window=window, label=label, start=iso(start_ms),
                    end=iso(max(int(r["utc_ms"]) for r in items)),
                    seconds=st["seconds"],
                    n=st["n"], ok200=st["ok200"], ok304=st["ok304"], avg_ms=st["avg_ms"],
                    p95_ms=st["p95_ms"], rps=st["rps"], errors=st["errors"],
                    error_pct=st["error_pct"]))
            # facility per-window row
            hik = fac.get("hikari", "N/A")
            if isinstance(hik, dict):
                hik_text = (f"active={hik['active']},max={hik['max']},idle={hik['idle']},"
                            f"pending={hik['pending']}")
            else:
                hik_text = "N/A"
            digs = fac.get("digests", [])
            sql_calls = sum(int(d["count"]) for d in digs) if digs else "N/A"
            sql_rows_examined = sum(int(d["rows_examined"]) for d in digs) if digs else "N/A"
            sql_lock_ms = round(sum(float(d["lock_ms"]) for d in digs), 3) if digs else "N/A"
            top_digest = digs[0]["text"][:120] if digs else "N/A"
            facility_rows.append(dict(
                run=run["run_id"], module=run["module"], scenario=run["scenario"], vu=run["vu"],
                window=window, start=iso(int(windows.get(window, {}).get("start_ms", 0))) if window in windows else iso(start_ms),
                end=iso(int(windows.get(window, {}).get("end_ms", 0))) if window in windows else iso(end_ms),
                points=fac.get("points", 0),
                sql_calls=sql_calls, sql_rows=sql_rows_examined, sql_lock_ms=sql_lock_ms,
                sql_p95="N/A", top_sql=top_digest,
                lock_cur=fac.get("mysql_lock_current_peak", "N/A"),
                lock_waits=fac.get("mysql_lock_waits_delta", "N/A"),
                lock_time_ms=fac.get("mysql_lock_time_ms_delta", "N/A"),
                deadlocks=fac.get("mysql_deadlocks_delta", "N/A"),
                hikari=hik_text, hikari_acquire_ms="N/A", hikari_timeout="N/A",
                cpu_pct=fac.get("process_cpu_pct", "N/A"),
                host_cpu_pct=fac.get("host_cpu_pct", "N/A"),
                heap_peak_B=fac.get("heap_peak_B", "N/A"),
                heap_end_B=fac.get("heap_end_B", "N/A"),
                gc_count=fac.get("gc_count_delta", "N/A"),
                gc_pause_ms=fac.get("gc_pause_ms", "N/A"),
                tomcat_busy=fac.get("tomcat_busy_peak", "N/A"),
                tomcat_threads=fac.get("tomcat_threads_peak", "N/A"),
                recv_q="N/A",
                source=fac.get("source", "N/A"),
                missing=fac.get("reason", "acquire/timeout 字段 Hikari MBean 未暴露；window P95 由 digest 汇总表无法得出；"
                                           "recv_q 在 Windows 无 ss；RSS/主机磁盘 I/O 未采集"),
            ))
            for digest_row in digs[:8]:
                sql_rows.append(dict(
                    run=run["run_id"], scenario=run["scenario"], vu=run["vu"], window=window,
                    digest=(digest_row["digest"] or "")[:16],
                    text=(digest_row["text"] or "")[:160],
                    count=digest_row["count"], total_ms=digest_row["total_ms"],
                    avg_ms=digest_row["avg_ms"], rows_examined=digest_row["rows_examined"],
                    rows_sent=digest_row["rows_sent"], no_index=digest_row["no_index"],
                    select_scan=digest_row["select_scan"], lock_ms=digest_row["lock_ms"],
                    errors=digest_row["errors"], p95_ms="N/A"))
    lines.append(render_table(metric_rows, [
        ("run", "run ID"), ("module", "模块"), ("scenario", "场景"), ("vu", "VU"),
        ("window", "窗口/标签组"), ("label", "标签/整体"), ("start", "UTC 起"), ("end", "UTC 止"),
        ("seconds", "有效秒"), ("n", "样本"), ("ok200", "200"), ("ok304", "304"),
        ("avg_ms", "均值 ms"), ("p95_ms", "P95 ms"), ("rps", "RPS"),
        ("errors", "错误"), ("error_pct", "错误率 %")]))
    lines.append("## 设施关联窗口表（SQL / Hikari / JVM / CPU / GC）")
    lines.append(render_table(facility_rows, [
        ("run", "run ID"), ("scenario", "场景"), ("vu", "VU"), ("window", "窗口"),
        ("start", "UTC 起"), ("end", "UTC 止"), ("points", "5s 点"),
        ("sql_calls", "SQL 次数"), ("sql_rows", "扫描行"), ("sql_lock_ms", "SQL 锁 ms"),
        ("sql_p95", "SQL P95 ms"), ("top_sql", "主要 SQL digest 文本"),
        ("lock_cur", "当前锁等待峰值"), ("lock_waits", "锁等待 Δ"), ("lock_time_ms", "锁等待时间 Δ ms"),
        ("deadlocks", "死锁 Δ"), ("hikari", "Hikari active/max/idle/pending"),
        ("hikari_acquire_ms", "acquire ms"), ("hikari_timeout", "timeout Δ"),
        ("cpu_pct", "进程 CPU %"), ("host_cpu_pct", "主机 CPU %"),
        ("heap_peak_B", "堆峰值 B"), ("heap_end_B", "结束堆 B"),
        ("gc_count", "GC 次 Δ"), ("gc_pause_ms", "GC 暂停 ms Δ"),
        ("tomcat_busy", "忙线程峰值"), ("tomcat_threads", "线程峰值"),
        ("recv_q", "Recv-Q"), ("source", "指标来源/单位"), ("missing", "N/A 原因")]))
    lines.append("## SQL digest 明细（每窗口按总耗时前 8 条）")
    lines.append("窗口 P95 列为 N/A：`performance_schema.events_statements_summary_by_digest` 只保留累计值，"
                 "本机未启用按请求保留的完整历史采样；扫描行、锁时间和无索引计数取窗口差值。")
    lines.append(render_table(sql_rows, [
        ("run", "run ID"), ("scenario", "场景"), ("vu", "VU"), ("window", "窗口"),
        ("digest", "digest"), ("text", "SQL 摘要文本"), ("count", "次数"),
        ("total_ms", "总耗时 ms"), ("avg_ms", "均值 ms"), ("p95_ms", "窗口 P95 ms"),
        ("rows_examined", "扫描行"), ("rows_sent", "返回行"), ("no_index", "无索引"),
        ("select_scan", "全表扫描"), ("lock_ms", "锁时间 ms"), ("errors", "错误")]))
    lines.append("## N/A 与缺口说明")
    lines.append("- 旧日志运行（`20261215t150328z`、`20261215t150429z`）和旧 2 人校准（`20261215t145919z`）"
                 "在引入本机设施采样之前产生，设施列保持 N/A，未与其它 run ID 的设施数据交叉关联。")
    lines.append("- 本机接口设施来自 `loadtest` profile 的 `/__loadtest/metrics` MBean 快照和独立 MySQL 连接，"
                 "采样每 5 秒一次，另含阶段起止点；5 秒频率无法捕获短批次内部的瞬时排队，"
                 "Recv-Q/accept backlog、RSS、主机磁盘 I/O、GC 单次最长暂停、连接池 acquire 分位与 "
                 "timeout 计数器未暴露或未采集，均为 N/A。")
    lines.append("- Hikari MBean 只暴露 active/idle/total/pending；max 列值 `10(config)` 来自 "
                 "`application-dev.yml` 的 `maximum-pool-size: 10`（MBean 未暴露 MaxConnections），"
                 "不是运行时观测值。auth-tasks 正式档采集时该本地端点尚未加入 Tomcat 域查询，"
                 "Tomcat 忙线程/线程峰值列为 N/A；office 新运行已包含 Tomcat MBean 采样。")
    lines.append("- acquire 毫秒和 timeout 增量需要额外指标库，本机替身未接入。")
    lines.append("- 业务样本来自 JMeter JTL 与 flow 记录 CSV；整体 P95 由同一有效窗口原始请求耗时合并计算，"
                 "不平均各接口 P95。混合窗口中的进程/数据库指标为同窗口共享值，不按标签拆分。")
    lines.append("- 推送校准与对账证据详见 `performance/office.md`：本报告只关联同一窗口的业务样本与设施采样，"
                 "不报告真实设备送达率。`notification-read` 是独立未读探测账号的单线程探针，"
                 "单个样本包含标读前后未读数与读态校验请求，不作为普通读取接口 P95 与阈值直接横比。")
    lines.append("## 复现命令")
    lines.append("```bash\nbash performance/auth-tasks.sh calibrate\nbash performance/auth-tasks.sh measure\n"
                 "bash performance/office/run.py calibrate\nbash performance/office/run.py measure\n"
                 "python performance/report.py\n```")
    (ROOT / "performance" / "report.md").write_text("\n\n".join(lines) + "\n",
                                                    encoding="utf-8", newline="\n")
    print("wrote", ROOT / "performance" / "report.md", "rows", len(metric_rows))


def render_table(rows_data, columns):
    if not rows_data:
        return "（无数据）"
    out = ["|" + "|".join(title for _, title in columns) + "|",
           "|" + "---|" * len(columns)]
    for row in rows_data:
        cells = []
        for key, _ in columns:
            value = row.get(key, "")
            text = "" if value is None else str(value)
            cells.append(text.replace("|", "\\|").replace("\n", " "))
        out.append("|" + "|".join(cells) + "|")
    return "\n".join(out)


if __name__ == "__main__":
    main()
