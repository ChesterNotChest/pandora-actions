"""在共享 GUI 原有业务夹具之后追加日志专用账号池。

原业务夹具（auth-tasks + office）必须先完成播种。本模块只追加：
- 一个独立命名的测试专用部门；
- 按窗口和线程计算的合成日志员工（数据库自增主键，不按固定偏移推导）；
- manifest 中的分窗口、线程、迭代匿名键清单；
- baseline 中的原有基线快照、追加计数、无重叠与当天日志为空检查结果。

账号使用独立命名空间 ``perfjournal-``，不会写入原 ``accounts`` 数组，
``founder_id``、``read_probe_id``、客户授权、任务与日历派生 ID 均保持不变。
"""
from __future__ import annotations

import copy
import json
import math
from pathlib import Path

import pymysql

NAMESPACE = "perfjournal"
DEFAULT_WARMUP_SECONDS = 60
DEFAULT_SAMPLE_SECONDS = 600
DEFAULT_TIERS = (10, 30, 50, 100, 200)


def keys_per_thread(seconds) -> int:
    seconds = int(seconds)
    if seconds < 0:
        raise ValueError("窗口秒数不能为负数")
    return int(math.ceil(seconds / 60.0))


def capacity_for(threads: int, warmup_seconds: int = DEFAULT_WARMUP_SECONDS,
                 sample_seconds: int = DEFAULT_SAMPLE_SECONDS) -> dict:
    threads = int(threads)
    if threads < 0:
        raise ValueError("线程数不能为负数")
    warmup_keys = keys_per_thread(warmup_seconds)
    sample_keys = keys_per_thread(sample_seconds)
    warmup_total = threads * warmup_keys
    sample_total = threads * sample_keys
    return {
        "threads": threads,
        "warmup_seconds": int(warmup_seconds),
        "sample_seconds": int(sample_seconds),
        "keys_per_thread": {"warmup": warmup_keys, "sample": sample_keys},
        "warmup": warmup_total,
        "sample": sample_total,
        "total": warmup_total + sample_total,
    }


def _require(condition, message: str):
    if not condition:
        raise RuntimeError(message)


def _read_json(path: Path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def _write_json(path: Path, value):
    Path(path).write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n",
                          encoding="utf-8")


def _original_baseline_base(baseline: dict) -> dict:
    return copy.deepcopy(baseline)


def extend_journal_pool(host, port, user, password, database, password_hash,
                        out_dir: Path, threads: int,
                        warmup_seconds: int = DEFAULT_WARMUP_SECONDS,
                        sample_seconds: int = DEFAULT_SAMPLE_SECONDS) -> dict:
    """向已由 office fixture 播种完成的运行目录追加日志账号池并返回 manifest。"""
    out_dir = Path(out_dir)
    threads = int(threads)
    if threads <= 0:
        # 未选日志场景默认追加零个账号，不改变原 manifest/baseline 格式。
        return _read_json(out_dir / "manifest.json")
    capacity = capacity_for(threads, warmup_seconds, sample_seconds)
    _require(capacity["total"] > 0, "日志账号池容量不能为零")

    manifest_path = out_dir / "manifest.json"
    baseline_path = out_dir / "baseline.json"
    manifest = _read_json(manifest_path)
    baseline = _read_json(baseline_path)
    day = str(manifest.get("day") or baseline.get("day") or "")
    _require(day, "夹具 manifest/baseline 缺少业务日期")
    _require(str(baseline.get("day")) == day, "manifest 与 baseline 业务日期不一致")
    _require(str(manifest.get("user_count", 0)) == "200", "原有业务夹具必须为 200 个业务账号")
    _require(int(manifest.get("founder_id", 0)) == 201, "原有创始人派生 ID 必须为 201")
    _require(int(manifest.get("read_probe_id", 0)) == 202, "原有探针派生 ID 必须为 202")
    original = _original_baseline_base(baseline)
    original_account_ids = set()
    for key in manifest.get("accounts", {}):
        try:
            original_account_ids.add(int(key))
        except (TypeError, ValueError):
            continue
    _require(set(range(1, 201)).issubset(original_account_ids), "原业务账号数组不完整")
    _require(201 in original_account_ids and 202 in original_account_ids,
             "原创始人或探针账号不在 accounts 中")
    original_max_user_id = max(original_account_ids)

    original_counts = {
        "department": int(original["department"]),
        "team": int(original["team"]),
        "app_user": int(original["app_user"]),
        "journal": int(original["journal"]),
        "task": int(original["task"]),
        "task_user": int(original["task_user"]),
        "notification": int(original["notification"]),
        "notification_user": int(original["notification_user"]),
        "customer": int(original["customer"]),
        "customer_user": int(original["customer_user"]),
        "liaison": int(original["liaison"]),
    }
    _require(original_counts["app_user"] == original_max_user_id,
             "原业务基线用户数与 accounts 不一致，拒绝追加日志池")
    _require(original_counts["department"] == 20 and original_counts["team"] == 40,
             "原部门/团队基线与 200 账号夹具不一致")
    _require(original_counts["customer"] == 200 and original_counts["customer_user"] == 200,
             "原客户基线与 200 账号夹具不一致")

    day_compact = day.replace("-", "")
    dept_name = f"{NAMESPACE}-dept-{day_compact}"
    username_prefix = f"{NAMESPACE}-{day_compact}-"
    _require(len(username_prefix) + 5 <= 64, "日志账号命名空间超过用户名长度限制")

    conn = pymysql.connect(host=host, port=port, user=user, password=password,
                           database=database, charset="utf8mb4", autocommit=False)
    try:
        q = conn.cursor()
        # 只核对并追加，不重建、不改写原业务夹具。
        for table, expected in original_counts.items():
            q.execute(f"select count(*) from `{table}`")
            actual = int(q.fetchone()[0])
            _require(actual == expected, f"{table}: 原业务基线应为 {expected}，实际 {actual}")

        q.execute("select count(*) from journal where business_date=%s", (day,))
        today_journals = int(q.fetchone()[0])
        _require(today_journals == 0, f"业务日 {day} 已有 {today_journals} 条日志，无法建立空日志键池")
        q.execute("select count(*) from department where dept_name=%s", (dept_name,))
        _require(int(q.fetchone()[0]) == 0, f"专用日志部门已存在: {dept_name}")
        q.execute("select count(*) from app_user where username like %s",
                  (username_prefix + "%",))
        _require(int(q.fetchone()[0]) == 0, "日志账号命名空间已被占用")

        # 专用部门由数据库生成主键，避免依赖固定部门 ID 偏移。
        q.execute("insert into department(dept_name) values (%s)", (dept_name,))
        dept_id = int(q.lastrowid)
        q.execute("select dept_id, dept_name from department where dept_id=%s", (dept_id,))
        dept_row = q.fetchone()
        _require(dept_row is not None and dept_row[1] == dept_name, "专用部门主键校验失败")

        accounts = []
        for index in range(capacity["total"]):
            username = f"{username_prefix}{index:04d}"
            q.execute(
                """insert into app_user(username,password_hash,real_name,position_name,
                   phone,department_id,team_id) values (%s,%s,%s,'员工',%s,%s,NULL)""",
                (username, password_hash, f"J{index:04d}",
                 f"139{index:08d}", dept_id),
            )
            user_id = int(q.lastrowid)
            _require(user_id > original_max_user_id, "日志账号主键未追加在原业务账号之后")
            accounts.append({"user_id": user_id, "username": username,
                             "business_date": day})
        _require(len({a["user_id"] for a in accounts}) == len(accounts),
                 "日志账号主键重复")
        _require(len({a["username"] for a in accounts}) == len(accounts),
                 "日志账号用户名重复")

        # 以业务键（用户名）回查实际主键、部门归属和职位，并校验外键目标存在。
        placeholders = ",".join(["%s"] * len(accounts))
        usernames = [a["username"] for a in accounts]
        q.execute(
            f"""select user_id, username, department_id, position_name, status
                  from app_user where username in ({placeholders})""",
            tuple(usernames),
        )
        resolved = {row[1]: row for row in q.fetchall()}
        _require(len(resolved) == len(accounts), "业务键回查到的日志账号数量不一致")
        for account in accounts:
            row = resolved.get(account["username"])
            _require(row is not None and int(row[0]) == account["user_id"],
                     "日志账号业务键解析主键不一致")
            _require(int(row[2]) == dept_id, "日志账号未归属专用部门")
            _require(row[3] == "员工" and row[4] == "ENABLED", "日志账号职位或状态无效")
        q.execute("select dept_id from department where dept_id=%s", (dept_id,))
        _require(q.fetchone() is not None, "专用部门外键缺失")
        q.execute(
            f"""select count(*) from journal j join app_user u on u.user_id=j.creator_id
                 where u.username like %s and j.business_date=%s""",
            (username_prefix + "%", day),
        )
        pool_existing = int(q.fetchone()[0])
        _require(pool_existing == 0, "日志账号在业务日已有日志")
        q.execute("select count(*) from journal where business_date=%s", (day,))
        today_after = int(q.fetchone()[0])
        _require(today_after == 0, "追加账号后业务日日志不再为空")

        original_set = set(original_account_ids)
        added_ids = {a["user_id"] for a in accounts}
        overlap = len(original_set & added_ids)
        _require(overlap == 0, "日志账号与原业务账号主键重叠")

        tier_map = {}
        for tier in DEFAULT_TIERS:
            need = capacity_for(tier, warmup_seconds, sample_seconds)
            tier_map[str(tier)] = {
                "threads": tier,
                "warmup_required": need["warmup"],
                "sample_required": need["sample"],
                "total_required": need["total"],
                "satisfied": threads >= tier and capacity["total"] >= need["total"],
            }

        cursor = 0
        windows = {}
        for window_name, seconds, key_count in [
            ("warmup", int(warmup_seconds), capacity["keys_per_thread"]["warmup"]),
            ("sample", int(sample_seconds), capacity["keys_per_thread"]["sample"]),
        ]:
            keys = []
            for thread in range(threads):
                for iteration in range(key_count):
                    account = accounts[cursor]
                    cursor += 1
                    keys.append({
                        "window": window_name,
                        "thread": thread,
                        "iteration": iteration,
                        "key": f"{window_name}:{thread}:{iteration}",
                        "user_id": account["user_id"],
                        "username": account["username"],
                        "business_date": day,
                    })
            windows[window_name] = {
                "seconds": seconds,
                "keys_per_thread": key_count,
                "required": threads * key_count,
                "available": len(keys),
                "keys": keys,
            }
        _require(cursor == len(accounts), "键池未完整覆盖追加账号")
        all_key_ids = [k["user_id"] for w in windows.values() for k in w["keys"]]
        _require(len(all_key_ids) == len(set(all_key_ids)), "键池存在账号复用")
        source_ids = set(all_key_ids)
        _require(source_ids == added_ids, "键池账号集合与实际追加账号不一致")
        _require({k["business_date"] for w in windows.values() for k in w["keys"]} == {day},
                 "键池业务日期不一致")

        # 提交前再核对一次追加计数。
        q.execute("select count(*) from app_user where username like %s",
                  (username_prefix + "%",))
        _require(int(q.fetchone()[0]) == capacity["total"], "追加后的日志账号计数不一致")
        q.execute("select count(*) from department where dept_name=%s", (dept_name,))
        _require(int(q.fetchone()[0]) == 1, "专用部门计数不一致")
        q.execute("select count(*) from app_user")
        total_users_after = int(q.fetchone()[0])
        _require(total_users_after == original_counts["app_user"] + capacity["total"],
                 "追加账号后的 app_user 总数不一致")
        q.execute("select count(*) from department")
        total_departments_after = int(q.fetchone()[0])
        _require(total_departments_after == original_counts["department"] + 1,
                 "追加部门后的 department 总数不一致")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()

    pool = {
        "namespace": NAMESPACE,
        "business_date": day,
        "threads": threads,
        "warmup_seconds": int(warmup_seconds),
        "sample_seconds": int(sample_seconds),
        "keys_per_thread": capacity["keys_per_thread"],
        "account_count": capacity["total"],
        "required": {"warmup": capacity["warmup"], "sample": capacity["sample"],
                     "total": capacity["total"]},
        "available": {"warmup": windows["warmup"]["available"],
                      "sample": windows["sample"]["available"],
                      "total": len(accounts)},
        "department": {"dept_id": dept_id, "name": dept_name},
        "accounts": accounts,
        "windows": windows,
        "tiers": tier_map,
        "original_business_account_ids": sorted(original_account_ids),
        "added_user_ids": sorted(added_ids),
    }
    manifest["journal_pool"] = pool
    _write_json(manifest_path, manifest)

    baseline["original"] = original
    baseline["journal_pool"] = {
        "business_date": day,
        "namespace": NAMESPACE,
        "department_id": dept_id,
        "department_name": dept_name,
        "app_user_appended": capacity["total"],
        "app_user_total": total_users_after,
        "department_total": total_departments_after,
        "journal_on_business_date": today_after,
        "original_journal_on_business_date": today_journals,
        "pool_users_with_existing_journal_on_business_date": pool_existing,
        "duplicate_user_ids": 0,
        "overlap_with_business_accounts": overlap,
        "account_ids_from_database_insert": True,
        "original_business_baseline_preserved": True,
        "appended_keys": {"warmup": capacity["warmup"], "sample": capacity["sample"],
                          "total": capacity["total"]},
        "tier_capacity": tier_map,
        "checks": {
            "no_overlap_with_business_accounts": overlap == 0,
            "no_duplicate_user_ids": True,
            "business_day_journal_empty": today_after == 0,
            "pool_business_day_journal_empty": pool_existing == 0,
            "original_counts_unchanged": True,
            "business_key_resolution_verified": True,
        },
    }
    _write_json(baseline_path, baseline)
    return manifest
