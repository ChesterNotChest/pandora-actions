# standard--backend-admin-web-hosting Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端 Web 产物的托管

#### Scenario: 访问管理端根路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:74-85（源码人工复核，非自动化断言）：同时注册 `/admins` 与 `/admins/**` 到同一 handler，避免根路径无人匹配
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:150-159：`@DisplayName("挂载根：/admins 与 /admins/ 都返回入口 HTML")`，两个路径均断言 200 且正文等于 index 字节
- Assertion scope: 根路径返回入口页正文而非 404/空响应。

#### Scenario: 应用正常加载

- Test/check:
  - [X] pandora_actions/tool/check_web_release.dart:498-529（源码人工复核，非自动化断言）：校验 index.html 的 `<base href>` 已替换且等于 `/admins/`、资源引用不得指向外部地址
  - [X] scripts/build-admin-web.sh:98-110（源码人工复核，非自动化断言）：构建期校验 `useLocalCanvasKit` 与内嵌中文字体存在，缺失即失败
  - [X] pandora_actions/test/core/runtime/web_release_tool_test.dart:458-475：`缺少内嵌中文字体、占位符未替换、base href 不符都判失败` 用构造的产物目录验证工具判定（:60-66 为该用例使用的 `<base href="/admins/">` 夹具构造）
  - [ ] 覆盖缺口：没有自动化断言"浏览器实际渲染出界面、无空白页"；浏览器级测量归 `frontend--client-entrypoints`，本规格内无对应单测
- Assertion scope: 资源路径前缀与本地化资源完整性被静态校验，不等于真机渲染验收。

### Requirement: 单页应用深链回退

#### Scenario: 直接访问深层路由

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:163-180（源码人工复核，非自动化断言）：非静态资源路径回退到 `index.html`
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:135-148：`@DisplayName("深链回退：无扩展名客户端路由返回入口 HTML，并带稳定 URL 缓存语义")`
- Assertion scope: 深层路由返回入口 HTML 正文、`text/html` 类型，且不带 immutable。

#### Scenario: 页面内刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:135-148：刷新与直达是同一 GET 语义，同一用例断言 200 而非 404
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:220-231（源码人工复核，非自动化断言）：无扩展名路径才回退，刷新同一路由不会落入 404 分支
- Assertion scope: 同一路由重复 GET 稳定返回入口页。

#### Scenario: 静态资源不被回退

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:158-161（源码人工复核，非自动化断言）：真实资源先经受限解析器解析后原样返回
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:194-205：`@DisplayName("字体变体：gzip 正文解压后与源字体逐字节一致、MIME 为 font/ttf")`，正文为资源本身
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:372-381：`@DisplayName("URI path 解码：文件名中的 '+' 不会被当成空格")`，命中真实文件按名返回
- Assertion scope: 存在资源返回资源字节，不返回 `ADMIN-INDEX`。

#### Scenario: 静态资源确实缺失

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:164-171（源码人工复核，非自动化断言）：`looksLikeStaticAsset` 命中则 404，不解析为 index
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:435-450（源码人工复核，非自动化断言）：缺失响应设 `Cache-Control: no-store`，不带长期缓存
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:160-176：`@DisplayName("缺失静态资源：404 且不返回入口 HTML、不设长期缓存")`，覆盖 `main.dart.js.map`、`assets/missing.js`、`canvaskit/missing.wasm`、字体
- Assertion scope: 状态 404、`no-store`、正文不含入口 HTML 标记。

### Requirement: 基础路径与服务端挂载路径一致

#### Scenario: 资源引用前缀正确

- Test/check:
  - [X] pandora_actions/tool/check_web_release.dart:506-517（源码人工复核，非自动化断言）：`<base href>` 必须等于传入的 `/admins/`，不一致即报"与服务端挂载路径不一致"
  - [X] pandora_actions/tool/check_entrypoint_isolation.dart:115-127（源码人工复核，非自动化断言）：应用内路径不得重复写 `/admins/` 前缀
  - [X] pandora_actions/test/entrypoints_test.dart:105-118：`路由表不手工重复 /admins 前缀（基础路径由构建参数提供）`；:77 断言 `admin.info.baseHref == '/admins/'`
- Assertion scope: 全部资源请求由同一 base href 派生，源码内无重复或缺失前缀。

#### Scenario: 两端配置互相指认

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:42-45（源码人工复核，非自动化断言）：注释指明必须与客户端 `--base-href=/admins/`、`pandora_actions/lib/main_admin.dart`、`web/index.html` 成对修改
  - [X] scripts/build-admin-web.sh:37-39（源码人工复核，非自动化断言）：`ADMIN_BASE_HREF="/admins/"` 并注明与 `AdminWebConfig.ADMIN_PATH` 成对修改
  - [X] pandora_actions/web/index.html:4-9 与 pandora_actions/lib/main_admin.dart:12-18（源码人工复核，非自动化断言）：客户端侧注释回指 `standard--backend-admin-web-hosting`
- Assertion scope: 两侧各有一处指向对方的成对修改说明。

### Requirement: 构建产物不入版本库

#### Scenario: 产物目录被忽略

- Test/check:
  - [X] .gitignore:66-71（源码人工复核，非自动化断言）：`pandora_server/src/resources/static/admins/` 整体忽略
  - [X] scripts/build-admin-web.sh:119-125（源码人工复核，非自动化断言）：产物拷贝到该目录后提示"已被 .gitignore 忽略"
- Assertion scope: `git status` 中不出现该目录（忽略规则覆盖整个产物根）。

### Requirement: 预压缩资源按 HTTP 内容编码协商分发

#### Scenario: 三类大资源实际经过压缩传输

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:239-254（源码人工复核，非自动化断言）：按 `Accept-Encoding` 选 `.br`/`.gz` 变体作为正文
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:178-205：JS 与字体两条用例断言 `Content-Encoding: gzip`、原 MIME、`Vary` 及解压后逐字节一致
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::wasmGzipMatchesSourceBytes：`@DisplayName("引擎 Wasm：gzip 正文解压后与源文件逐字节一致、MIME 为 application/wasm")`
  - [X] scripts/ci/tests/test_precompress_admin_web.py:24-29（源码人工复核，非自动化断言）：`main.dart.js`、`canvaskit.wasm`、`NotoSansSC-VF.ttf` 三类均生成 gzip 变体且解压还原
- Assertion scope: JS、Wasm 与字体都经 HTTP gzip 协商返回，MIME 正确且解压后与源字节一致；预压缩测试另证明三类资源都能生成可复现变体。
- Coverage note: HTTP 用例使用临时目录中的合成 Wasm/字体夹具，不是最终镜像；没有从真实服务端镜像读取 `canvaskit.wasm`。

#### Scenario: 客户端只接受原始编码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:242-247（源码人工复核，非自动化断言）：命中 `identity` 直接取原始资源、`contentEncoding` 置空
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:207-217：`@DisplayName("identity 回退：不返回压缩正文")`，断言无 `Content-Encoding` 且正文等于源字节
- Assertion scope: 无压缩头、正文为原始字节。

#### Scenario: 客户端排除某种编码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:322-365（源码人工复核，非自动化断言）：`acceptedEncodings` 按 q 值降序、`q=0` 排除、全部不可接受时返回空列表
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:219-229：`@DisplayName("q=0 排除 gzip：退回原始正文")`
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:231-238：`@DisplayName("全部编码不可接受：406 且保留 Vary")`
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:339-370：`acceptedEncodingsFollowQualityOrder` 覆盖 q 排序、非法 q、越界 q
- Assertion scope: 被排除编码不再被选中，全排除返回 406 且带 `Vary`。

### Requirement: 稳定资源地址重校验且缓存不阻碍版本更新

#### Scenario: 同版本条件请求

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:263-277（源码人工复核，非自动化断言）：ETag 由正文 SHA-256 生成，`If-None-Match` 命中返回 304
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:240-260：`@DisplayName("条件请求：未变资源返回 304 且无正文，重复校验头保持一致")`
- Assertion scope: 304 无正文、ETag 与 Cache-Control 与首次一致；首次请求为完整正文。

#### Scenario: 字体目录不等于内容哈希

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:266-269（源码人工复核，非自动化断言）：无论路径都在稳定 URL 策略下设 `Cache-Control: no-cache`，全文无 `immutable` 分支
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:194-205：字体位于 `assets/fonts/NotoSansSC-VF.ttf` 仍走协商与内容 ETag
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:135-148：断言 `Cache-Control` 不含 `immutable`
- Assertion scope: 资源目录位置不触发 immutable，字体/引擎按稳定 URL 重校验。

#### Scenario: 发布和回滚均可见

- Test/check:
  - [ ] 覆盖缺口：无跨版本（发布新镜像/回滚）的端到端验收；现有用例只覆盖单实例内同一文件的内容变化，不验证"旧入口与新资源不混用"
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:266-269（源码人工复核，非自动化断言）：机制上每次重校验，不缓存旧入口（`no-cache` + 内容 ETag）
- Assertion scope: 仅证明"可被重校验"，未证明新旧版本不混用的发布/回滚过程。

#### Scenario: 修改内容但保留文件时间戳

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:263-264（源码人工复核，非自动化断言）：ETag 取自正文字节哈希，不读文件时间戳
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java:262-288：`@DisplayName("内容变化：即使时间戳不变，旧 ETag 也不得换回 304")`
- Assertion scope: 旧 ETag 提交后返回 200 与新正文、新 ETag。

### Requirement: 静态托管验收使用最终镜像与真实 HTTP 响应

#### Scenario: 镜像中有压缩文件但分发未启用

- Test/check:
  - [ ] 覆盖缺口：没有从最终镜像起实例、用真实 HTTP 请求断言协商结果的验收脚本；`precompress_admin_web.py:1-4` 明确声明"不声称服务端协商正确，需要 final-image HTTP acceptance"
  - [X] scripts/precompress_admin_web.py:76-119（源码人工复核，非自动化断言）：只校验文件与清单一致（存在 `.gz` 不等于分发启用）
- Assertion scope: 当前证据只到"文件存在且可解压"，缺失判据与 105 行要求的失败结论均未实现。

#### Scenario: 版本发布校验失败

- Test/check:
  - [ ] 覆盖缺口：无"记录资源 URL、请求编码、响应头与失败原因并阻断发布"的校验实现；Jenkinsfile 的发布后验证只有健康检查（Jenkinsfile:177-199），不涉及编码/缓存/跨版本
  - [X] scripts/ci/run_checks.py:84-85：`frontend-build` 会在压缩清单校验失败时以非零码终止
- Assertion scope: 现有阻断点仅覆盖构建期清单一致性，未覆盖发布前的 HTTP 验收。

### Requirement: 内容版本字体分片复用缓存

#### Scenario: 刷新复用已加载分片
- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::内容版本字体分片长期缓存而稳定字体重校验`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web`
- Assertion scope: 服务端测试验证真实资源响应 immutable 与稳定字体条件 GET 的 304；浏览器使用同一缓存上下文刷新验收页后复用分片正文。
- Coverage note: 浏览器使用本地验收服务，服务端框架测试和浏览器检查组合仍不代替最终部署镜像验收。

#### Scenario: 字体更新与缺失分片
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_content_version_and_bootstrap`
  - [X] `pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::缺失内容版本字体不长期缓存`
- Assertion scope: 修改分片字节使版本校验失败；重新生成版本摘要与引导引用相符，旧内容重新生成恢复同一路径；服务端不存在分片返回 404，无 immutable。
- Coverage note: 未涵盖最终镜像之间实际发布回滚。
