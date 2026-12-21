"""旧根地址与返回栈. From pandora_actions with Python Playwright and Chrome:
flutter build web --release --base-href=/admins/ --target=integration_test/admin_legacy_root_test.dart --output=build/legacy-web
python tool/admin_legacy_root.py
"""
import json
import math
import tempfile
from io import BytesIO
from zipfile import ZipFile
import threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright

root = Path("build/legacy-web").resolve()


class Site(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/before":
            return self.respond(b'<a href="/admins/">Open</a>', "text/html")
        if path == "/api/admin/auth/setup":
            return self.respond(b'{"success":true,"data":{"pending":false}}', "application/json")
        if path.startswith("/api/"):
            return self.respond(b'{"code":"NOT_FOUND","message":"fixture"}', "application/json", 404)
        if not path.startswith("/admins/"):
            return self.send_error(404)
        file = (root / path.removeprefix("/admins/")).resolve()
        if not file.is_relative_to(root):
            return self.send_error(404)
        if file.name == "flutter_bootstrap.js":
            # Only test build assets, without the deployment hash postprocessor.
            parts = {p.name: p.name for p in root.glob("*.part.js")}
            script = file.read_text(encoding="utf-8").replace(
                'entrypointBaseUrl: "code/"', 'entrypointBaseUrl: "./"'
            ).replace("const pandoraDeferredParts = {};", "const pandoraDeferredParts = " + json.dumps(parts) + ";")
            return self.respond(script.encode(), "application/javascript")
        if not file.is_file():
            file = root / "index.html"
        self.respond(file.read_bytes(), self.guess_type(str(file)))

    def respond(self, body, mime, status=200):
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def workbook():
    # Synthetic cells only. Exercise the real file chooser, parser and draft table.
    buf = BytesIO()
    rows = []
    for i in range(1, 52):
        values = (["会员备注", "会员到期日", "会员权益已省金额", "活动参与次数", "未中奖次数", "下单时间"]
                  if i == 1 else [f"样例客户{i}", "2028-01-01", "30", "8", "2", "2026-10-01 08:30:00"])
        cells = "".join(f'<c r="{col}{i}" t="inlineStr"><is><t>{value}</t></is></c>'
                        for col, value in zip("ABCDEF", values))
        rows.append(f'<row r="{i}">{cells}</row>')
    with ZipFile(buf, "w") as sheet:
        sheet.writestr("xl/workbook.xml", '<workbook><sheets><sheet id="s1"/></sheets></workbook>')
        sheet.writestr("xl/_rels/workbook.xml.rels", '<Relationships><Relationship Id="s1" Target="worksheets/s1.xml"/></Relationships>')
        sheet.writestr("xl/worksheets/s1.xml", '<worksheet><sheetData>' + "".join(rows) + '</sheetData></worksheet>')
    return buf.getvalue()


def check_import(page, origin):
    page.goto(origin + "/admins/customer-import")
    page.wait_for_load_state("networkidle")
    page.set_default_timeout(7000)

    for name, data in [("invalid.xlsx", b"invalid"), ("example.xlsx", workbook())]:
        with page.expect_file_chooser() as picker:
            page.get_by_role("button", name="选择 Excel").first.click(force=True)
        picker.value.set_files({"name": name, "mimeType": "application/octet-stream", "buffer": data})
        if name == "invalid.xlsx":
            page.get_by_text("无法读取 Excel", exact=False).first.wait_for()
    page.get_by_text("样例客户2", exact=True).first.wait_for()
    page.mouse.move(410, 560)
    page.mouse.wheel(0, 5000)
    last = page.get_by_role("button", name="排除第 51 行")
    last.wait_for()
    assert page.get_by_text("客户名称", exact=True).first.is_visible()
    last.click(force=True)
    page.get_by_role("button", name="恢复第 51 行").wait_for()
    print("Excel validation, table scrolling and last-row exclusion OK")


with ThreadingHTTPServer(("127.0.0.1", 0), Site) as server, sync_playwright() as pw:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    origin = f"http://127.0.0.1:{server.server_port}"
    for zoom in [1, 1.25]:
        with tempfile.TemporaryDirectory() as profile:
            prefs = Path(profile) / "Default" / "Preferences"
            prefs.parent.mkdir()
            prefs.write_text(json.dumps({"partition": {"default_zoom_level": {"x": math.log(zoom, 1.2)}}}))
            browser = pw.chromium.launch_persistent_context(
                profile, channel="chrome", headless=True, viewport={"width": 1600, "height": 900})
            page = browser.pages[0]
            assert page.evaluate("[innerWidth, innerHeight, devicePixelRatio]") == [1600/zoom, 900/zoom, zoom]
            page.on("pageerror", lambda e: print(str(e)[:300]))
            page.add_init_script('''window.actions = []; for(const key of ["replaceState","pushState"]) {
              const original = history[key].bind(history);
              history[key] = (...args) => {window.actions.push([key,args[2]]);return original(...args)};
            }''')
            calls = []
            page.on("request", lambda r: calls.append(urlsplit(r.url).path) if "/api/" in r.url else None)
            page.goto(origin + "/before")
            length = page.evaluate("history.length")
            page.get_by_text("Open").click()
            try:
                page.wait_for_url(origin + "/admins/goals", timeout=20000)
                page.wait_for_function("performance.getEntriesByType('resource').some(r => r.name.includes('/api/goals'))", timeout=12000)
                page.wait_for_load_state("networkidle")
                tree = page.locator("body").aria_snapshot()
                assert "目标管理" in tree and "首页" not in tree, tree
                assert page.evaluate("window.actions") == [["replaceState", "/admins/"], ["replaceState", "/admins/goals"]]
                assert page.evaluate("history.length") == length + 1
                assert set(calls) <= {"/api/admin/auth/setup","/api/goals", "/api/goals/home"}, calls
                assert "/api/goals/home" in calls
                page.go_back()
                page.wait_for_url(origin + "/before")
                page.goto(origin + "/admins/goals/archive?source=bookmark")
                page.wait_for_load_state("networkidle")
                assert page.url == origin + "/admins/goals/archive?source=bookmark"
                print(zoom, "history and deep link OK", calls)
                check_import(page, origin)
            except Exception:
                print(page.url, calls)
                page.screenshot(path="build/legacy-failure.png")
                print(page.locator("body").aria_snapshot()[-900:])
                server.shutdown()
                raise
            finally:
                browser.close()
    server.shutdown()
