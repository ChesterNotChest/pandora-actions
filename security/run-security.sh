#!/usr/bin/env bash
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
usage() {
  cat <<'USAGE'
usage: security/run-security.sh --help
       security/run-security.sh suite
       security/run-security.sh static
       security/run-security.sh sqlmap [--base-url URL] [--evidence-dir DIR]
       security/run-security.sh report

suite  运行 SecurityAuthTest、SecurityAccessTest、SecuritySqlInjectionTest、SecurityFileTest
static 校验 security/sql-review.json 与源码的静态 SQL 审查清单
sqlmap 对隔离本机服务执行只读 sqlmap 扫描并写脱敏摘要
report 汇总 Surefire/静态/扫描证据生成 security/security-report.md
退出码：0 成功；1 发现失败/可疑项；2 用法、环境或工具阻塞。
USAGE
}
if [ $# -eq 0 ]; then usage >&2; exit 2; fi
case "$1" in
  --help|-h) usage; exit 0 ;;
  suite)
    shift
    if [ "${PANDORA_MYSQL_TEST:-}" != "true" ]; then
      echo "suite requires PANDORA_MYSQL_TEST=true and an isolated test database" >&2
      exit 2
    fi
    maven_bin="mvn"
    if ! command -v "$maven_bin" >/dev/null 2>&1; then
      if [ -x "$ROOT/pandora_server/mvnw" ]; then maven_bin="$ROOT/pandora_server/mvnw"; else echo "Maven not available" >&2; exit 2; fi
    fi
    "$maven_bin" -f "$ROOT/pandora_server/pom.xml" -Dtest=SecurityAuthTest,SecurityAccessTest,SecuritySqlInjectionTest,SecurityFileTest test
    rc=$?
    [ "$rc" -eq 0 ] && exit 0 || exit 1
    ;;
  static)
    shift
    python "$ROOT/security/check_sql_review.py" "$@"
    exit $?
    ;;
  sqlmap)
    shift
    python "$ROOT/security/run_sqlmap_readonly.py" "$@"
    exit $?
    ;;
  report)
    shift
    python "$ROOT/security/report.py" "$@"
    exit $?
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
