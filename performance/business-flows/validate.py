"""运行前环境、夹具、日志键池与会话校验。

本模块不访问网络和数据库，所有函数均为纯校验逻辑，供运行器与检查脚本共用，
也便于单元测试直接验证拒绝路径。
"""
from __future__ import annotations

import datetime as dt
import json
from pathlib import Path

REQUIRED_BASE_URL = "http://127.0.0.1:18080"
REQUIRED_DB_HOST = "127.0.0.1"
REQUIRED_DB_PORT = 33306
REQUIRED_DB_NAME = "runtime_test"
REQUIRED_DB_USER = "fixture"
REQUIRED_PROFILE = "dev,loadtest"
SCENARIOS = (
    "task-query",
    "task-write",
    "task-calendar-browse",
    "journal-write",
    "customer-query",
    "task-review-and-acceptance",
)
DEFAULT_WARMUP_SECONDS = 60
DEFAULT_SAMPLE_SECONDS = 600
DEFAULT_TIERS = (10, 30, 50, 100, 200)
TIER_REQUIREMENTS = {10: 110, 30: 330, 50: 550, 100: 1100, 200: 2200}


class ValidationError(RuntimeError):
    """环境、会话、夹具或键池不满足运行前条件。"""


def _require(ok, message):
    if not ok:
        raise ValidationError(message)


def load_value(value, default=None):
    if value is None:
        return default
    if isinstance(value, (str, Path)):
        path = Path(value)
        if path.exists():
            return json.loads(path.read_text(encoding="utf-8"))
    return value


def business_date_today():
    return dt.datetime.now(dt.timezone(dt.timedelta(hours=8))).date().isoformat()


def _text(value):
    return "" if value is None else str(value).strip()


def _norm_base_url(value):
    return _text(value).rstrip("/")


def _same(value, expected):
    return _text(value) == _text(expected)


def validate_session(env, state=None, expected_base_url=REQUIRED_BASE_URL,
                     expected_db_host=REQUIRED_DB_HOST,
                     expected_db_port=REQUIRED_DB_PORT,
                     expected_db_name=REQUIRED_DB_NAME,
                     expected_db_user=REQUIRED_DB_USER,
                     expected_profile=REQUIRED_PROFILE):
    env = load_value(env) or {}
    state = load_value(state)
    _require(isinstance(env, dict), "环境配置格式无效")
    _require(_norm_base_url(env.get("baseUrl")) == _norm_base_url(expected_base_url),
             f"后端 URL 与共享 GUI 会话不一致: {env.get('baseUrl')!r}")
    _require(_same(env.get("dbHost"), expected_db_host),
             f"MySQL 主机与会话不一致: {env.get('dbHost')!r}")
    _require(_same(env.get("dbPort"), expected_db_port),
             f"MySQL 端口与会话不一致: {env.get('dbPort')!r}")
    _require(_same(env.get("dbName"), expected_db_name),
             f"MySQL 数据库与会话不一致: {env.get('dbName')!r}")
    if env.get("dbUser") is not None:
        _require(_same(env.get("dbUser"), expected_db_user),
                 f"MySQL 用户与会话不一致: {env.get('dbUser')!r}")
    _require(_same(env.get("profile"), expected_profile),
             f"Spring profile 与会话不一致: {env.get('profile')!r}")
    if state is not None:
        _require(isinstance(state, dict), "运行状态文件格式无效")
        if "profile" in state:
            state_profile = "prod" if _text(state.get("profile")) == "prod" else "dev,loadtest"
            _require(state_profile == _text(env.get("profile")),
                     f"state profile 与 env profile 不一致: {state_profile!r} != {env.get('profile')!r}")
        if "runDir" in state and "runDir" in env:
            _require(Path(_text(state.get("runDir"))).resolve() ==
                     Path(_text(env.get("runDir"))).resolve(),
                     "state 与 env 的 runDir 不一致")
    return env


def _load_properties(value):
    if isinstance(value, (str, Path)):
        path = Path(value)
        if path.exists() and path.suffix.lower() == ".properties":
            result = {}
            for line in path.read_text(encoding="utf-8").splitlines():
                stripped = line.strip()
                if not stripped or stripped.startswith("#") or stripped.startswith("!"):
                    continue
                if "=" in stripped:
                    key, val = stripped.split("=", 1)
                elif ":" in stripped:
                    key, val = stripped.split(":", 1)
                else:
                    continue
                result[key.strip()] = val.strip()
            return result
    return load_value(value) or {}


def validate_jmeter_props(jmeter_props, env, require_all=True):
    jmeter_props = _load_properties(jmeter_props)
    env = load_value(env) or {}
    _require(isinstance(jmeter_props, dict), "JMeter 属性格式无效")
    fields = [
        ("baseUrl", _norm_base_url(env.get("baseUrl"))),
        ("dbHost", _text(env.get("dbHost"))),
        ("dbPort", _text(env.get("dbPort"))),
        ("dbName", _text(env.get("dbName"))),
        ("profile", _text(env.get("profile"))),
    ]
    for key, expected in fields:
        if key in jmeter_props or require_all:
            _require(key in jmeter_props, f"JMeter 启动参数缺少 {key}")
            actual = _norm_base_url(jmeter_props[key]) if key == "baseUrl" else _text(jmeter_props[key])
            _require(actual == expected,
                     f"JMeter 参数 {key} 与共享 GUI 会话不一致: {actual!r} != {expected!r}")
    return True


def validate_manifest_core(manifest, baseline=None, expected_business_date=None):
    manifest = load_value(manifest)
    baseline = load_value(baseline)
    _require(isinstance(manifest, dict), "manifest 缺失或格式无效")
    day = _text(manifest.get("day"))
    _require(day, "manifest 缺少业务日期")
    try:
        dt.date.fromisoformat(day)
    except ValueError as ex:
        raise ValidationError(f"manifest 业务日期无效: {day}") from ex
    expected = expected_business_date or business_date_today()
    _require(day == expected, f"manifest 业务日期 {day} 与当前业务日 {expected} 不一致")
    _require(int(manifest.get("user_count", 0)) == 200, "原业务账号数必须为 200")
    _require(int(manifest.get("founder_id", 0)) == 201, "创始人派生 ID 必须保持 201")
    _require(int(manifest.get("read_probe_id", 0)) == 202, "探针派生 ID 必须保持 202")
    accounts = manifest.get("accounts")
    _require(isinstance(accounts, dict), "manifest 缺少 accounts")
    _require(all(str(uid) in accounts for uid in range(1, 201)),
             "原 200 个业务账号在 manifest 中不完整")
    _require(all(str(uid) in accounts for uid in (201, 202)),
             "创始人或探针账号在 manifest 中缺失")
    customers = manifest.get("customers")
    _require(isinstance(customers, dict) and len(customers) == 200,
             "原客户夹具必须保持 200 个")
    _require(all(str(uid) in customers and int(customers[str(uid)]) == uid
                 for uid in range(1, 201)),
             "原客户派生 ID 被改写")
    for uid in range(1, 201):
        acc = accounts[str(uid)]
        _require(isinstance(acc, dict) and acc.get("role") in ("head", "employee"),
                 f"业务账号 {uid} 角色无效")
        _require(isinstance(acc.get("default_ids"), list) and acc["default_ids"],
                 f"业务账号 {uid} 任务查询派生 ID 缺失")
        _require(isinstance(acc.get("filter_ids"), list) and acc["filter_ids"],
                 f"业务账号 {uid} 筛选派生 ID 缺失")
        _require(isinstance(acc.get("calendar_ids"), list) and acc["calendar_ids"],
                 f"业务账号 {uid} 日历派生 ID 缺失")
        _require(int(acc.get("calendar_task_id", 0)) in [int(x) for x in acc["calendar_ids"]],
                 f"业务账号 {uid} 日历任务 ID 不在日历集合中")
        _require(int(acc.get("customer_id", 0)) == uid,
                 f"业务账号 {uid} 客户派生 ID 被改写")
    if baseline is not None:
        baseline = load_value(baseline)
        _require(isinstance(baseline, dict), "baseline 格式无效")
        _require(_text(baseline.get("day")) == day, "baseline 与 manifest 业务日期不一致")
        expected_counts = {
            "department": 20, "team": 40, "app_user": 202,
            "journal": 201, "task": 12000, "task_user": 12000,
            "customer": 200, "customer_user": 200, "liaison": 0,
            "founder_id": 201, "read_probe_id": 202, "unread_probe": 100,
        }
        for key, value in expected_counts.items():
            _require(int(baseline.get(key, -1)) == value,
                     f"原业务 baseline.{key} 应保持 {value}，实际 {baseline.get(key)!r}")
        _require(list(baseline.get("history", [])) == [20, 100, 500],
                 "原通知历史分桶基线被改写")
        _require(list(baseline.get("unread", [])) == [5, 20, 100],
                 "原未读分桶基线被改写")
        original = baseline.get("original")
        if original is not None:
            _require(isinstance(original, dict) and int(original.get("app_user", -1)) == 202,
                     "baseline.original 原基线快照被改写")
    return manifest


def validate_journal_pool(manifest, baseline=None, threads=10,
                          warmup_seconds=DEFAULT_WARMUP_SECONDS,
                          sample_seconds=DEFAULT_SAMPLE_SECONDS,
                          expected_business_date=None, existing_journal_count=0):
    manifest = validate_manifest_core(manifest, baseline=baseline,
                                      expected_business_date=expected_business_date)
    baseline = load_value(baseline)
    threads = int(threads)
    warmup_seconds = int(warmup_seconds)
    sample_seconds = int(sample_seconds)
    _require(threads >= 1, "线程数必须为正整数")
    _require(warmup_seconds >= 0 and sample_seconds >= 0,
             "窗口秒数不能为负数")
    _require(int(existing_journal_count or 0) == 0,
             "业务日已有日志，拒绝运行：无法使用空日志键")
    pool = manifest.get("journal_pool")
    _require(isinstance(pool, dict), "manifest 缺少 journal_pool 日志账号池")
    day = _text(manifest.get("day"))
    _require(_text(pool.get("business_date")) == day,
             "日志键池业务日期与 manifest 不一致")
    _require(_text(pool.get("namespace")) == "perfjournal",
             "日志账号池未使用独立命名空间")
    _require(int(pool.get("warmup_seconds", -1)) == warmup_seconds,
             "日志池预热窗口与本次运行不一致")
    _require(int(pool.get("sample_seconds", -1)) == sample_seconds,
             "日志池采样窗口与本次运行不一致")
    warmup_keys = int((pool.get("keys_per_thread") or {}).get("warmup", -1))
    sample_keys = int((pool.get("keys_per_thread") or {}).get("sample", -1))
    import math
    expected_warmup_keys = int(math.ceil(warmup_seconds / 60.0))
    expected_sample_keys = int(math.ceil(sample_seconds / 60.0))
    _require(warmup_keys == expected_warmup_keys,
             f"预热每线程键数应为 {expected_warmup_keys}，实际 {warmup_keys}")
    _require(sample_keys == expected_sample_keys,
             f"采样每线程键数应为 {expected_sample_keys}，实际 {sample_keys}")
    need_warmup = threads * warmup_keys
    need_sample = threads * sample_keys
    need_total = need_warmup + need_sample
    _require(int(pool.get("account_count", 0)) >= need_total,
             f"日志池账号容量不足：需要 {need_total}，实际 {pool.get('account_count')}")
    windows = pool.get("windows")
    _require(isinstance(windows, dict) and "warmup" in windows and "sample" in windows,
             "日志池缺少 warmup/sample 窗口")
    seen_users = set()
    seen_usernames = set()
    seen_keys = set()
    original_account_ids = set()
    for key in (manifest.get("accounts") or {}):
        try:
            original_account_ids.add(int(key))
        except (TypeError, ValueError):
            pass
    accounts_by_id = {}
    for acc in pool.get("accounts") or []:
        try:
            uid = int(acc["user_id"])
        except (KeyError, TypeError, ValueError) as ex:
            raise ValidationError("日志池账号缺少有效主键") from ex
        username = _text(acc.get("username"))
        _require(uid > 0 and username, "日志池账号主键或用户名无效")
        _require(_text(acc.get("business_date")) == day,
                 "日志池账号业务日期不一致")
        _require(uid not in accounts_by_id, "日志池账号主键重复")
        _require(uid not in original_account_ids, "日志账号混入原业务账号主键")
        accounts_by_id[uid] = username
    _require(len(accounts_by_id) == int(pool.get("account_count", -1)),
             "日志池账号数量与 account_count 不一致")
    for window_name, seconds, per_thread, required in [
        ("warmup", warmup_seconds, warmup_keys, need_warmup),
        ("sample", sample_seconds, sample_keys, need_sample),
    ]:
        window = windows[window_name]
        _require(int(window.get("seconds", -1)) == seconds,
                 f"{window_name} 窗口秒数不一致")
        _require(int(window.get("keys_per_thread", -1)) == per_thread,
                 f"{window_name} 每线程键数不一致")
        _require(int(window.get("required", -1)) == int(window.get("available", -2)),
                 f"{window_name} 键池容量未满足所需")
        keys = window.get("keys")
        _require(isinstance(keys, list), f"{window_name} 缺少键清单")
        _require(len(keys) >= required,
                 f"{window_name} 键数量不足：需要 {required}，实际 {len(keys)}")
        wanted = {}
        for entry in keys:
            try:
                thread = int(entry["thread"])
                iteration = int(entry["iteration"])
                uid = int(entry["user_id"])
            except (KeyError, TypeError, ValueError) as ex:
                raise ValidationError(f"{window_name} 键条目字段不完整") from ex
            _require(entry.get("window") == window_name, "键条目的窗口标记不一致")
            _require(thread >= 0, f"{window_name} 键包含负线程号 {thread}")
            _require(0 <= iteration < per_thread,
                     f"{window_name} 键迭代号超出窗口容量: {iteration}")
            _require(_text(entry.get("business_date")) == day,
                     "键条目业务日期不一致")
            key_id = (window_name, thread, iteration)
            _require(key_id not in seen_keys, f"日志键重复: {key_id}")
            seen_keys.add(key_id)
            _require(uid not in seen_users, f"预热与采样键池账号复用: {uid}")
            seen_users.add(uid)
            username = _text(entry.get("username"))
            _require(accounts_by_id.get(uid) == username and username,
                     f"键条目的实际账号无法从 manifest 追溯: {uid}")
            _require(username not in seen_usernames, f"日志键用户名复用: {username}")
            seen_usernames.add(username)
            if thread < threads:
                wanted[(thread, iteration)] = entry
        for thread in range(threads):
            for iteration in range(per_thread):
                _require((thread, iteration) in wanted,
                         f"{window_name} 缺少线程 {thread} 迭代 {iteration} 的键")
    _require(seen_users == set(accounts_by_id), "键池账号集合与 manifest 日志账号不一致")
    if baseline is not None:
        baseline = load_value(baseline)
        stats = baseline.get("journal_pool") or {}
        _require(isinstance(stats, dict) and stats, "baseline 缺少日志池追加检查结果")
        _require(_text(stats.get("business_date")) == day, "baseline 日志池业务日期不一致")
        _require(int(stats.get("journal_on_business_date", 1)) == 0,
                 "baseline 记录业务日已有日志")
        _require(int(stats.get("pool_users_with_existing_journal_on_business_date", 1)) == 0,
                 "baseline 记录日志账号当日已有日志")
        _require(int(stats.get("overlap_with_business_accounts", 1)) == 0,
                 "baseline 记录日志账号与原账号重叠")
        _require(int(stats.get("duplicate_user_ids", 1)) == 0,
                 "baseline 记录日志账号主键重复")
        checks = stats.get("checks") or {}
        for name in ("no_overlap_with_business_accounts", "no_duplicate_user_ids",
                     "business_day_journal_empty", "pool_business_day_journal_empty",
                     "original_counts_unchanged", "business_key_resolution_verified"):
            _require(checks.get(name) is True, f"baseline 日志池检查未通过: {name}")
    return pool


def validate_run_context(env, state=None, manifest=None, baseline=None,
                         scenario=None, threads=10,
                         warmup_seconds=DEFAULT_WARMUP_SECONDS,
                         sample_seconds=DEFAULT_SAMPLE_SECONDS,
                         jmeter_props=None, expected_business_date=None,
                         existing_journal_count=0, require_journal_pool=False):
    env = validate_session(env, state=state)
    if scenario is not None:
        _require(scenario in SCENARIOS, f"未知场景: {scenario}")
    manifest = validate_manifest_core(manifest, baseline=baseline,
                                      expected_business_date=expected_business_date)
    if jmeter_props is not None:
        validate_jmeter_props(jmeter_props, env, require_all=True)
    if require_journal_pool or scenario == "journal-write":
        validate_journal_pool(manifest, baseline=baseline, threads=threads,
                              warmup_seconds=warmup_seconds,
                              sample_seconds=sample_seconds,
                              expected_business_date=expected_business_date,
                              existing_journal_count=existing_journal_count)
    return manifest


def verify_runner_rejections(env, state=None, manifest=None, baseline=None,
                             threads=10, warmup_seconds=DEFAULT_WARMUP_SECONDS,
                             sample_seconds=DEFAULT_SAMPLE_SECONDS):
    """验证运行器会拒绝会话、端口、profile、日期、容量、重复与已有日志等错误输入。"""
    import copy
    env = load_value(env) or {}
    state = copy.deepcopy(load_value(state))
    manifest = copy.deepcopy(load_value(manifest))
    baseline = copy.deepcopy(load_value(baseline))
    date = _text(manifest.get("day")) if isinstance(manifest, dict) else None
    results = {}

    def rejected(name, fn):
        try:
            fn()
        except ValidationError as ex:
            results[name] = str(ex)
            return
        raise AssertionError(f"运行前校验未拒绝错误输入: {name}")

    bad = copy.deepcopy(env)
    bad["baseUrl"] = "http://127.0.0.1:18081"
    rejected("session_base_url", lambda: validate_session(bad, state=state))
    bad = copy.deepcopy(env)
    bad["dbPort"] = "3306"
    rejected("mysql_port", lambda: validate_session(bad, state=state))
    bad = copy.deepcopy(env)
    bad["profile"] = "prod"
    rejected("spring_profile", lambda: validate_session(bad, state=state))
    rejected("business_date", lambda: validate_run_context(
        env, state=state, manifest=manifest, baseline=baseline,
        scenario="journal-write", threads=threads, warmup_seconds=warmup_seconds,
        sample_seconds=sample_seconds,
        expected_business_date="2099-01-01"))

    def insufficient():
        m = copy.deepcopy(manifest)
        m["journal_pool"]["account_count"] = int(threads) * 2
        validate_journal_pool(m, baseline=baseline, threads=threads,
                              warmup_seconds=warmup_seconds,
                              sample_seconds=sample_seconds,
                              expected_business_date=date)
    rejected("journal_capacity", insufficient)

    def duplicate():
        m = copy.deepcopy(manifest)
        pool = m["journal_pool"]
        first = pool["windows"]["warmup"]["keys"][0]["user_id"]
        pool["windows"]["sample"]["keys"][0]["user_id"] = first
        validate_journal_pool(m, baseline=baseline, threads=threads,
                              warmup_seconds=warmup_seconds,
                              sample_seconds=sample_seconds,
                              expected_business_date=date)
    rejected("journal_duplicate_key", duplicate)
    rejected("existing_log_today", lambda: validate_run_context(
        env, state=state, manifest=manifest, baseline=baseline,
        scenario="journal-write", threads=threads, warmup_seconds=warmup_seconds,
        sample_seconds=sample_seconds, expected_business_date=date,
        existing_journal_count=1))
    return results
