#!/usr/bin/env python3
"""Read-only local SQL injection scan wrapper. Always writes sanitized summary files."""
from __future__ import annotations
import argparse, json, os, re, shutil, subprocess, sys, tempfile, urllib.parse, urllib.request
from pathlib import Path
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[1]
FORBIDDEN = ("--dump", "--file", "--os-shell", "--sql-shell", "--reg-read", "--passwords")
MARKERS = re.compile(
    r"(?i)(is vulnerable|injection point|parameter .* is vulnerable|sqlmap identified the following injection point)"
)
BLOCK_MARKERS = re.compile(
    r"(?i)(unable to connect to the target url|connection refused|connection timed out|"
    r"connection reset|timed out|name or service not known|temporary failure in name resolution|"
    r"too many requests|rate limit|http error 403|http error 429|service unavailable|bad gateway)"
)


def write_summary(evidence: Path, status: str, reason: str, endpoints: list, details=None, exit_code=2):
    evidence.mkdir(parents=True, exist_ok=True)
    data = {
        "status": status,
        "reason": reason,
        "exitCode": exit_code,
        "baseUrl": next((e.get("url") for e in endpoints if isinstance(e, dict) and e.get("url")), None) if endpoints else None,
        "scanned": details or [],
        "toolAvailable": shutil.which("sqlmap") is not None,
        "timestamp": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
    }
    (evidence / "summary.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    lines = [f"# SQL-09 sqlmap readonly scan summary", "", f"- status: **{status}**", f"- reason: {reason}", f"- exitCode: {exit_code}", ""]
    if details:
        lines += ["| endpoint | method | status | marker |", "|---|---|---|---|"]
        for d in details:
            lines.append(f"| {d.get('path')} | {d.get('method')} | {d.get('httpStatus')} | {d.get('marker', '')} |")
    (evidence / "summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return exit_code


def http_json(method, url, body=None, token=None, timeout=30):
    data = json.dumps(body).encode() if body is not None else None
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read()
            return resp.status, json.loads(raw.decode()) if raw else None
    except Exception as exc:
        return 0, {"error": str(exc)}


def sanitize(text: str, token: str) -> str:
    return (text or "").replace(token, "<redacted>") if token else (text or "")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default=os.environ.get("SECURITY_BASE_URL", "http://127.0.0.1:18080"))
    parser.add_argument("--evidence-dir", default=os.environ.get("SECURITY_EVIDENCE_DIR", str(ROOT / "security/evidence/sqlmap")))
    args = parser.parse_args()
    evidence = Path(args.evidence_dir)
    # Ensure the directory exists before the first log/summary write, including blocked paths.
    evidence.mkdir(parents=True, exist_ok=True)
    base = args.base_url.rstrip("/")
    details = []
    manifest_meta = []
    token = ""
    try:
        parsed = urllib.parse.urlparse(base)
        if parsed.hostname not in ("127.0.0.1", "localhost", "::1") or parsed.scheme != "http":
            return write_summary(evidence, "blocked", "base-url must be loopback http", [], exit_code=2)
        user = os.environ.get("SECURITY_SQLMAP_USER", "")
        password = os.environ.get("SECURITY_SQLMAP_PASSWORD", "")
        if not user or not password:
            return write_summary(evidence, "blocked", "SECURITY_SQLMAP_USER/SECURITY_SQLMAP_PASSWORD missing", [], exit_code=2)
        sqlmap = shutil.which("sqlmap")
        if not sqlmap:
            return write_summary(evidence, "blocked", "sqlmap executable not available", [], exit_code=2)
        status, body = http_json("POST", base + "/api/auth/login", {"username": user, "password": password})
        if status != 200 or not isinstance(body, dict) or not body.get("success"):
            return write_summary(evidence, "blocked", f"login failed (http={status})", [], exit_code=2)
        data = body.get("data") or {}
        token = data.get("token") or ""
        uid = (data.get("user") or {}).get("userId")
        if not token or not uid:
            return write_summary(evidence, "blocked", "login response missing token/userId", [], exit_code=2)
        stat_c, customers = http_json("GET", base + "/api/customers?page=0&size=20", token=token)
        stat_t, tasks = http_json("GET", base + "/api/tasks?page=0&size=20", token=token)
        stat_j, journals = http_json("GET", base + f"/api/journals/recent?creatorId={uid}&page=0&size=20", token=token)

        def items(resp):
            return (resp.get("data") or {}).get("items") if isinstance(resp, dict) else None

        ci, ti, ji = items(customers), items(tasks), items(journals)
        if stat_c != 200 or stat_t != 200 or stat_j != 200 or not ci or not ti or not ji:
            return write_summary(evidence, "blocked", "cannot discover visible customer/task/journal fixture ids", [], exit_code=2)
        cid = ci[0].get("id")
        tid = ti[0].get("id")
        jid = ji[0].get("id")
        if cid is None or tid is None or jid is None:
            return write_summary(evidence, "blocked", "discovered fixture ids missing", [], exit_code=2)
        manifest = [
            ("GET", "/api/tasks", {"keyword": "alpha", "page": 0, "size": 20}),
            ("GET", "/api/notifications", {"page": 0, "size": 20, "filter": "ALL", "category": "ALL"}),
            ("GET", "/api/notifications/unread-count", {}),
            ("GET", "/api/customers", {"keyword": "c", "page": 0, "size": 20}),
            ("GET", f"/api/customers/{cid}/liaisons", {"page": 0, "size": 20}),
            ("GET", f"/api/tasks/{tid}", {}),
            ("GET", f"/api/journals/{jid}", {}),
            ("GET", "/api/comments", {"targetType": "TASK", "targetId": tid, "page": 0, "size": 20}),
        ]
        manifest_meta = [
            {"method": m, "path": p, "url": base + p + ("?" + urllib.parse.urlencode(pars) if pars else "")}
            for m, p, pars in manifest
        ]
        suspicious = False
        for method, path, params in manifest:
            url = base + path + ("?" + urllib.parse.urlencode(params) if params else "")
            code, _ = http_json(method, url, token=token)
            if code != 200:
                details.append({"method": method, "path": path, "httpStatus": code, "marker": "baseline-not-200"})
                return write_summary(evidence, "blocked", f"baseline request not 200 for {path}", manifest_meta, details, exit_code=2)
            # Keep sqlmap's raw output directory in a temp folder because target.txt
            # records the Authorization header; only sanitized stdout/stderr is retained.
            try:
                with tempfile.TemporaryDirectory(prefix="pandora-sqlmap-") as sqlmap_out:
                    cmd = [
                        sqlmap, "-u", url, "--batch", "--risk=1", "--level=2", "--flush-session", "--crawl=0",
                        f"--header=Authorization: Bearer {token}", "--timeout=10", "--retries=0",
                        "--output-dir", sqlmap_out,
                    ]
                    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
                output = (proc.stdout or "") + (proc.stderr or "")
                returncode = proc.returncode
            except subprocess.TimeoutExpired as exc:
                output = (exc.stdout or "") if isinstance(exc.stdout, str) else ""
                returncode = -1
                sanitized_timeout = sanitize(output, token)
                slug = path.strip("/").replace("/", "_").replace("{", "").replace("}", "")
                (evidence / f"sqlmap-{slug}.txt").write_text(sanitized_timeout, encoding="utf-8")
                details.append({"method": method, "path": path, "httpStatus": code, "marker": "timeout"})
                return write_summary(evidence, "blocked", f"sqlmap timed out on {path}", manifest_meta, details, exit_code=2)
            marker = bool(MARKERS.search(output))
            blocked_output = bool(BLOCK_MARKERS.search(output))
            marker_label = "suspect" if marker else ("blocked-output" if blocked_output else "")
            detail = {"method": method, "path": path, "httpStatus": code, "marker": marker_label}
            details.append(detail)
            sanitized = sanitize(output, token)
            slug = path.strip("/").replace("/", "_").replace("{", "").replace("}", "")
            # Use .txt so sanitized logs are not excluded by the repository-wide *.log rule.
            (evidence / f"sqlmap-{slug}.txt").write_text(sanitized, encoding="utf-8")
            if marker:
                suspicious = True
                continue
            if blocked_output:
                return write_summary(evidence, "blocked", f"sqlmap reported connection/target block on {path}", manifest_meta, details, exit_code=2)
            if returncode != 0:
                return write_summary(evidence, "blocked", f"sqlmap non-zero exit code={returncode} on {path}", manifest_meta, details, exit_code=2)
        return write_summary(
            evidence, "suspect" if suspicious else "clean",
            "scan completed" if not suspicious else "injection markers found",
            manifest_meta, details, exit_code=1 if suspicious else 0,
        )
    except Exception as exc:
        # Never leave a run without summary; never include secrets in the reason.
        reason = f"wrapper error: {type(exc).__name__}"
        return write_summary(evidence, "blocked", reason, manifest_meta, details, exit_code=2)


if __name__ == "__main__":
    sys.exit(main())
