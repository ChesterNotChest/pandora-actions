"""Join raw request intervals, process observations and GC pauses for module B."""
import csv
from collections import defaultdict

from metrics import (NA, gc_events, os_metrics, peak, request_interval, resource, rows, stats, utc)


def save(path, data):
    with path.open("w", encoding="utf-8", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=data[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(data)


def split_by(samples, *keys):
    groups = defaultdict(list)
    for sample in samples:
        groups[tuple(sample[k] for k in keys)].append(sample)
    return sorted(groups.items())


def overlap(samples, a, b):
    for r in samples:
        start, end = request_interval(r)
        if start < b and end > a:
            yield r


def aggregate(directory):
    requests = rows(directory/"samples.csv")
    points = rows(directory/"jmx.csv")
    proc, host = os_metrics(directory)
    pauses, bounds = gc_events(directory)
    summary, detail, series, gc = [], [], [], []
    keys = ("label", "role", "bucket", "path", "page", "mode", "status")
    for window in rows(directory/"windows.csv"):
        name = window["window"]
        start, end = int(window["start"]), int(window["end"])
        group = [r for r in requests if r["window"] == name]
        jmx = [p for p in points if p["window"] == name]
        slices = [(name, start, end)]
        if name == "recovery":
            slices.append(("last-minute", end-60000, end))
        for segment, a, b in slices:
            ident = dict(run=directory.parent.name, instance="app-"+directory.name, window=segment,
                         vu=window["vu"], start_utc=utc(a), end_utc=utc(b), seconds=(b-a)/1000)
            subset, selected = group, jmx
            if segment != name:
                subset = [r for r in group if a <= int(r["utc_ms"]) < b]
                selected = [dict(min(jmx, key=lambda p: abs(int(p["utc_ms"])-a)), kind="start")]
                selected.extend(r for r in jmx if int(r["utc_ms"]) > int(selected[0]["utc_ms"]))
            response = stats(subset, ident["seconds"])
            usage = resource(selected, proc, host, pauses, a, b)
            summary.append(dict(**ident, **response, peak=peak(subset), **usage,
                                gc_start=utc(bounds[0]), gc_end=utc(bounds[1])))
            for key, matches in split_by(subset, *keys):
                detail.append(dict(**ident, **dict(zip(keys, key)), **stats(matches, ident["seconds"])))
            if name != segment:
                continue
            for left, right in zip(jmx, jmx[1:]):
                t0, t1 = int(left["utc_ms"]), int(right["utc_ms"])
                if t1 <= t0:
                    continue
                bucket = [r for r in group if t0 <= int(r["utc_ms"]) < t1]
                inflight = list(overlap(group, t0, t1))
                usage = resource([left, right], proc, host, pauses, t0, t1)
                # OS readings are independent intervals. Join by their ending UTC second.
                ps = [r for r in proc if t0 < r[0] <= t1]
                vm = [r for r in host if t0 < r[0] <= t1]
                series.append(dict(run=ident["run"], instance=ident["instance"], window=name,
                                   vu=window["vu"], start_utc=utc(t0), end_utc=utc(t1),
                                   peak=peak(inflight), busy=right["busy"], threads=right["threads"],
                                   recv_q=right["recv_q"], heap_B=right["heap_B"],
                                   rss_KiB=ps[-1][2] if ps else NA, pid_pct=ps[-1][1] if ps else NA,
                                   host_pct=vm[-1][1] if vm else NA,
                                   **{k:usage[k] for k in ("requests","http_errors","cpu_ms","gc_count","gc_ms")},
                                   **stats(bucket, (t1-t0)/1000)))
            for ts, finish, duration, event in pauses:
                if ts >= end or finish <= start:
                    continue
                hits = list(overlap(group, ts, finish))
                tail = [r for r in hits if float(r["elapsed_ms"]) >= response["p95_ms"]]
                gc.append(dict(run=ident["run"], instance=ident["instance"], window=name,
                               event=event, end_utc=utc(finish), pause_ms=duration,
                               overlaps=len(hits), at_or_above_p95=len(tail),
                               labels=" ".join(sorted({r["label"] for r in tail})) or "—"))
    return summary, detail, series, gc


def table(data, cols):
    return "\n".join(["|"+"|".join(cols.values())+"|", "|"+"---|"*len(cols)] +
                     ["|"+"|".join(str(r[k]) for k in cols)+"|" for r in data])


def publish(root, captures):
    output = root/"evidence"/"runtime"
    summary, detail, series, pauses = [], [], [], []
    for directory in captures:
        for target, values in zip((summary,detail,series,pauses),aggregate(directory)):
            target.extend(values)
    save(output/"summary.csv", summary)
    save(output/"groups.csv", detail)
    save(output/"timeline.csv", series)
    with (output/"pauses.csv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames="run instance window event end_utc pause_ms overlaps at_or_above_p95 labels".split(),
                                lineterminator="\n")
        writer.writeheader()
        writer.writerows(pauses)
    write_markdown(root, captures, summary, pauses)


def write_markdown(root, captures, summary, pauses):
    calibration, *official = captures
    version = (official[0].parent/"version.txt").read_text().strip()
    run, trial = official[0].parent.name, calibration.parent.name
    raw = "evidence/runtime"
    sections = []
    add = sections.append
    add("# 本地 HTTP 与 JVM 负载观测")
    add(f"正式运行 [{run}]({raw}/{run})，校准 [{trial}]({raw}/{trial})。采集版本 `{version}`。"
        "所有样本来自本机 Docker Desktop Linux 虚拟机，同机部署 MySQL、施压工具与单个应用实例。"
        "容器只共享回环网络，没有连接 ECS。结果仅反映这台机器和本次数据分布。")
    run_rows = [r for r in summary if r["run"] == run]
    mixed = {int(r["vu"]): r for r in run_rows if r["window"] == "mixed"}
    if not mixed:
        raise ValueError("runtime summary has no mixed windows")
    ordered_vu = sorted(mixed)
    low_vu, high_vu = ordered_vu[0], ordered_vu[-1]
    low, high = mixed[low_vu], mixed[high_vu]
    recovery = next((r for r in reversed(run_rows) if r["window"] == "recovery"), None)
    last = next((r for r in reversed(run_rows) if r["window"] == "last-minute"), None)
    sustained = [r for r in run_rows if r["window"] in ("mixed", "recovery", "last-minute")]
    add("## http")
    tiers_text = "/".join(str(v) for v in ordered_vu)
    recovery_text = (f"{high_vu} 人结束后保留前 10 人的会话继续 180 秒。"
                     if recovery is not None and last is not None else "最高档未包含回低档窗口。")
    add(f"正式档位：{tiers_text} 人；每档预热 60 秒，再混合采样 600 秒（2 人校准为 60 秒）。"
        + recovery_text +
        "last-minute 是回低档的最后 60 秒，不重复计入总量。吞吐和 P95 均从窗口内原始请求计算。")
    add(table(sustained, dict(window="窗口", vu="人数", seconds="秒", n="样本", ok200="200",
                              status304="304", avg_ms="均值 ms", p95_ms="P95 ms", rps="请求/s",
                              error_pct="错误 %", peak="在途峰值", busy="忙线程峰值", threads="总线程峰值",
                              recv_q="Recv-Q 峰值")))
    if low is not last:
        diff = last["p95_ms"]-low["p95_ms"]
        add(f"回低档末分钟 P95 相对 {low_vu} 人基线变化 {diff:+.3f} ms。"
            f"高档至末分钟，忙线程采样峰值从 {high['busy']} 变为 {last['busy']}，"
            f"监听队列峰值从 {high['recv_q']} 变为 {last['recv_q']}，"
            f"在途峰值从 {high['peak']} 变为 {last['peak']}。"
            "短请求可能落在两次采样之间。队列读数只代表采样瞬间的 accept backlog。")
    add("### 业务标签对照")
    interfaces, batches, conditional = [], [], []
    for directory in official:
        data = rows(directory/"samples.csv")
        size = directory.name
        mixed_rows = [r for r in data if r["window"] == "mixed"]
        seconds = mixed[int(size)]["seconds"]
        for (label,), group in split_by(mixed_rows, "label"):
            interfaces.append(dict(vu=size, label=label, share=round(100*len(group)/len(mixed_rows),2), **stats(group,seconds)))
        login = [r for r in data if r["label"] == "login"]
        spans = [r for r in run_rows if r["instance"] == "app-"+size and r["window"].startswith("login-")]
        total = sum(r["seconds"] for r in spans)
        cpu_ms = sum(r["cpu_ms"] for r in spans)
        batches.append(dict(vu=size, seconds=round(total,3), **stats(login,total),
                            cpu_ms=cpu_ms, per_login=round(cpu_ms/len(login),2)))
        for w in rows(directory/"windows.csv"):
            if w["window"] in ("cold","stable","invalidated"):
                hits = [r for r in data if r["window"] == w["window"] and r["mode"] != "ordinary"]
                conditional.append(dict(vu=size, phase=w["window"], task=w["task_fetch"], notice=w["notification_fetch"],
                                        **stats(hits,(int(w["end"])-int(w["start"]))/1000)))
    response = dict(n="样本",ok200="200",status304="304",avg_ms="均值 ms",p95_ms="P95 ms",rps="请求/s",error_pct="错误 %")
    add(table(interfaces, dict(vu="人数",label="混合标签", share="占比 %", **response)))
    add("独立登录每档 5 批，每人每批一次，批间验证身份。下表仅合并 5 个登录批次，分母为实际批次秒数之和。"
        "短批次的 P95 接近最大值，批次请求率不能外推为持续吞吐。")
    add(table(batches, dict(vu="人数",seconds="批次秒数",**response,cpu_ms="进程 CPU ms",per_login="CPU ms/请求")))
    add("进程 CPU 时间覆盖同一批次的所有线程，包含后台活动。并发登录时多个核同时工作，"
        "CPU 时间可以超过墙钟时长。对照混合窗口应使用实际并发时长和下表中的进程利用率。")
    add("### 首读、提前返回及重算")
    add("下表只统计任务月视图和通知首页请求。最后两列是整个窗口的 MySQL 表行读取增量，冷窗还包括主动浏览和未读数。"
        "稳定窗冻结写入并检查同一 ETag 与空正文。通过员工编辑任务同时推进任务和通知修订，"
        "该员工的月视图及负责人通知页发生变化，其余表示可能重算后仍返回 304。"
        "混合期日志写入推进通知修订，按最近一次成功写入后各会话的首次轮询标记 recomputed。")
    add(table(conditional, dict(vu="人数",phase="阶段",n="样本",ok200="200",status304="304",
                                p95_ms="P95 ms",task="task 行读取",notice="notification 行读取")))
    add("## jvm")
    add(table(sustained, dict(window="窗口",vu="人数",points="5s 点数",failed="失败",cpu_pct="JMX CPU %",
                              pid_pct="pidstat %",host_pct="主机忙 %",rss_KiB="RSS 峰值 KiB",
                              heap_B="堆峰值 B",heap_end_B="结束堆 B", gc_count="GC 次",gc_ms="GC 累计 ms",
                              pauses="暂停数",pause_ms="暂停 ms",longest_ms="最长 ms")))
    if recovery is not None and last is not None:
        add(f"从 {high_vu} 人混合到回低档末分钟，进程 CPU 从 {high['cpu_pct']}% 变为 {last['cpu_pct']}%，"
            f"结束堆用量变化 {int(last['heap_end_B'])-int(high['heap_end_B']):+d} B，"
            f"RSS 峰值变化 {last['rss_KiB']-high['rss_KiB']:+d} KiB。"
            "堆随 GC 周期波动，单次降载不足以判定内存泄漏。")
    tail = [p for p in pauses if p["run"] == run and p["at_or_above_p95"]]
    add(f"正式窗口中有 {len(tail)} 次暂停与所在窗口耗时达到 P95 的请求时间重叠。"
        "重叠按日志事件结束 UTC 减暂停毫秒数与请求区间相交计算，毫秒时间戳存在舍入误差，重叠本身不能证明因果。")
    if tail:
        add(table(tail, dict(instance="实例",window="窗口",end_utc="结束 UTC",pause_ms="暂停 ms",
                             at_or_above_p95="尾部请求数",labels="标签")))
    add("### 每窗采集与交接")
    add(f"[窗口汇总]({raw}/summary.csv) · [按角色、查询、历史桶及状态拆分]({raw}/groups.csv) · "
        f"[5 秒时序与批次差值]({raw}/timeline.csv) · [GC 暂停与请求重叠]({raw}/pauses.csv)。"
        "模块 B 可按 run、instance、window、vu 和 UTC 边界连接汇总，接口再按 label、role、path、page、bucket、mode、status 拆分。"
        "混合窗口内的进程指标为共享值，不应按标签相加。")
    add(table(summary, dict(instance="实例",window="窗口",seconds="秒",n="请求数",p95_ms="P95 ms",
                            points="5s 点",failed="失败",os_points="进程点",host_points="主机点",
                            requests="Tomcat 请求 Δ",http_errors="错误 Δ",cpu_ms="CPU ms",errors="错误类别")))
    for directory in captures:
        first = next(r for r in summary if r["instance"] == "app-"+directory.name)
        add(f"- [{first['instance']} 原始记录]({raw}/{directory.parent.name}/{directory.name})，"
            f"GC 日志覆盖 {first['gc_start']} 至 {first['gc_end']}。")
    add((root/"runtime"/"method.md").read_text(encoding="utf-8").strip())
    (root/"runtime.md").write_text("\n\n".join(sections)+"\n", encoding="utf-8", newline="\n")
