#!/usr/bin/env python3
"""
本地验证代理 —— 在浏览器里验证客户端，而后端仍是真实部署。

【为什么需要它】

部署目标用自签名证书（阿里云拦截未备案域名，只能用 IP，而公网 CA 不为裸
IP 签发证书，见 openspec/specs/transport-security）。这带来两个后果：

1. 自动化浏览器（Playwright / CDP 一类）在证书不受信时直接拒绝加载，
   连页面都渲染不出来；
2. 服务端**刻意不配 CORS** —— 管理端由服务端在 /admins 下同源托管，
   员工端 Web 形态同理。于是把客户端跑到 localhost 上再让它去调 ECS，
   会被浏览器按跨源拦下。

本脚本把这两件事一起解决：在本地起一个同源站点，静态文件取自本地构建产物，
/api 与 /actuator 反向代理到部署目标。对浏览器而言只有一个源，因此
既没有证书问题，也没有跨源问题；而应用拿到的是**真实后端与真实数据**。

【它不替代什么】

它不替代「在 ECS 上真实部署」这件事本身 —— 那只由流水线完成。本脚本只
用于在浏览器里看界面、点交互。

【用法】

    python scripts/local-verify-proxy.py <静态产物目录> [--port 8090] [--target https://8.153.105.132:8080]

例：
    flutter build web -t lib/main_field.dart
    python scripts/local-verify-proxy.py build/web

然后浏览器打开 http://localhost:8090
"""

import argparse
import http.server
import os
import ssl
import sys
import urllib.error
import urllib.request

# 代理过去的路径前缀。其余一律当静态文件处理，未命中则回退到 index.html
# （单页应用的深链回退，与服务端 AdminWebConfig 的行为一致）。
PROXIED_PREFIXES = ("/api/", "/actuator", "/v3/api-docs", "/swagger-ui")


class Handler(http.server.SimpleHTTPRequestHandler):
    target = ""
    upstream = None

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=self.directory_root, **kwargs)

    def _is_proxied(self):
        return self.path.startswith(PROXIED_PREFIXES)

    def _proxy(self, method):
        url = self.target + self.path
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else None

        # 只转发业务需要的头。Host 不转发 —— 目标是 IP + 端口，带了反而出错。
        headers = {
            k: v
            for k, v in self.headers.items()
            if k.lower() not in ("host", "connection", "accept-encoding")
        }

        req = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, context=self.upstream, timeout=120) as resp:
                payload = resp.read()
                self.send_response(resp.status)
                for k, v in resp.headers.items():
                    if k.lower() in ("transfer-encoding", "connection", "content-length"):
                        continue
                    self.send_header(k, v)
                self.send_header("Content-Length", str(len(payload)))
                self.end_headers()
                self.wfile.write(payload)
        except urllib.error.HTTPError as e:
            payload = e.read()
            self.send_response(e.code)
            ctype = e.headers.get("Content-Type", "application/json")
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
        except Exception as e:  # 目标不可达时给一个明确的 502，而不是断连
            msg = f'{{"success":false,"data":null,"error":{{"code":"UPSTREAM","message":"{e}","fields":{{}}}}}}'
            raw = msg.encode("utf-8")
            self.send_response(502)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

    def do_GET(self):
        if self._is_proxied():
            return self._proxy("GET")
        # 深链回退：路径不对应真实文件时给 index.html，让客户端路由接管。
        path = self.translate_path(self.path)
        if not os.path.exists(path) or os.path.isdir(path):
            index = os.path.join(self.directory_root, "index.html")
            if os.path.exists(index):
                self.path = "/index.html"
        return super().do_GET()

    def do_POST(self):
        return self._proxy("POST")

    def do_PUT(self):
        return self._proxy("PUT")

    def do_DELETE(self):
        return self._proxy("DELETE")

    def do_PATCH(self):
        return self._proxy("PATCH")

    def do_OPTIONS(self):
        # 同源之下浏览器不会发预检；真发了就照原样转给后端。
        return self._proxy("OPTIONS")

    def log_message(self, fmt, *args):
        sys.stderr.write("  %s\n" % (fmt % args))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("root", help="静态产物目录，如 build/web")
    ap.add_argument("--port", type=int, default=8090)
    ap.add_argument("--target", default="https://8.153.105.132:8080")
    args = ap.parse_args()

    if not os.path.isdir(args.root):
        print(f"!! 目录不存在：{args.root}", file=sys.stderr)
        return 1

    Handler.directory_root = os.path.abspath(args.root)
    Handler.target = args.target.rstrip("/")
    # 部署目标是自签名证书，这里不校验 —— 它本来就只用于本地看界面。
    ctx = ssl.create_default_context()
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE
    Handler.upstream = ctx

    srv = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"静态目录：{Handler.directory_root}")
    print(f"接口代理：{Handler.target}")
    print(f"打开：    http://localhost:{args.port}")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\n已停止")
    return 0


if __name__ == "__main__":
    sys.exit(main())
