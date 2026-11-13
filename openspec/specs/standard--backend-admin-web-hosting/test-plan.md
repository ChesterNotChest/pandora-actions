# standard--backend-admin-web-hosting Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端 Web 产物的托管

#### Scenario: 访问管理端根路径

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:74-85：同时注册 `/admins` 与 `/admins/**` 到同一 handler，避免根路径无人匹配
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:150-159：`@DisplayName("挂载根：/admins 与 /admins/ 都返回入口 HTML")`，两个路径均断言 200 且正文等于 index 字节
- Assertion scope: 根路径返回入口页正文而非 404/空响应。

#### Scenario: 应用正常加载

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/tool/check_web_release.dart:498-529：校验 index.html 的 `<base href>` 已替换且等于 `/admins/`、资源引用不得指向外部地址
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/scripts/build-admin-web.sh:98-110：构建期校验 `useLocalCanvasKit` 与内嵌中文字体存在，缺失即失败
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/test/core/runtime/web_release_tool_test.dart:60-66：构造带 `<base href="/admins/">` 的产物目录验证工具判定
  - [ ] 覆盖缺口：没有自动化断言"浏览器实际渲染出界面、无空白页"；浏览器级测量归 `frontend--client-entrypoints`，本规格内无对应单测
- Assertion scope: 资源路径前缀与本地化资源完整性被静态校验，不等于真机渲染验收。

### Requirement: 单页应用深链回退

#### Scenario: 直接访问深层路由

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:163-180：非静态资源路径回退到 `index.html`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:135-148：`@DisplayName("深链回退：无扩展名客户端路由返回入口 HTML，并带稳定 URL 缓存语义")`
- Assertion scope: 深层路由返回入口 HTML 正文、`text/html` 类型，且不带 immutable。

#### Scenario: 页面内刷新

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:135-148：刷新与直达是同一 GET 语义，同一用例断言 200 而非 404
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:220-231：无扩展名路径才回退，刷新同一路由不会落入 404 分支
- Assertion scope: 同一路由重复 GET 稳定返回入口页。

#### Scenario: 静态资源不被回退

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:158-161：真实资源先经受限解析器解析后原样返回
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:194-205：`@DisplayName("字体变体：gzip 正文解压后与源字体逐字节一致、MIME 为 font/ttf")`，正文为资源本身
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:372-381：`@DisplayName("URI path 解码：文件名中的 '+' 不会被当成空格")`，命中真实文件按名返回
- Assertion scope: 存在资源返回资源字节，不返回 `ADMIN-INDEX`。

#### Scenario: 静态资源确实缺失

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:164-171：`looksLikeStaticAsset` 命中则 404，不解析为 index
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:435-450：缺失响应设 `Cache-Control: no-store`，不带长期缓存
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:160-176：`@DisplayName("缺失静态资源：404 且不返回入口 HTML、不设长期缓存")`，覆盖 `main.dart.js.map`、`assets/missing.js`、`canvaskit/missing.wasm`、字体
- Assertion scope: 状态 404、`no-store`、正文不含入口 HTML 标记。

### Requirement: 基础路径与服务端挂载路径一致

#### Scenario: 资源引用前缀正确

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/tool/check_web_release.dart:506-517：`<base href>` 必须等于传入的 `/admins/`，不一致即报"与服务端挂载路径不一致"
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/tool/check_entrypoint_isolation.dart:115-127：应用内路径不得重复写 `/admins/` 前缀
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/test/entrypoints_test.dart:105-118：`路由表不手工重复 /admins 前缀（基础路径由构建参数提供）`；:77 断言 `admin.info.baseHref == '/admins/'`
- Assertion scope: 全部资源请求由同一 base href 派生，源码内无重复或缺失前缀。

#### Scenario: 两端配置互相指认

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:42-45：注释指明必须与客户端 `--base-href=/admins/`、`pandora_actions/lib/main_admin.dart`、`web/index.html` 成对修改
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/scripts/build-admin-web.sh:37-39：`ADMIN_BASE_HREF="/admins/"` 并注明与 `AdminWebConfig.ADMIN_PATH` 成对修改
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/web/index.html:4-9 与 c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_actions/lib/main_admin.dart:12-18：客户端侧注释回指 `standard--backend-admin-web-hosting`
- Assertion scope: 两侧各有一处指向对方的成对修改说明。

### Requirement: 构建产物不入版本库

#### Scenario: 产物目录被忽略

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/.gitignore:66-71：`pandora_server/src/resources/static/admins/` 整体忽略
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/scripts/build-admin-web.sh:119-125：产物拷贝到该目录后提示"已被 .gitignore 忽略"
- Assertion scope: `git status` 中不出现该目录（忽略规则覆盖整个产物根）。

### Requirement: 预压缩资源按 HTTP 内容编码协商分发

#### Scenario: 三类大资源实际经过压缩传输

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:239-254：按 `Accept-Encoding` 选 `.br`/`.gz` 变体作为正文
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:178-205：JS 与字体两条用例断言 `Content-Encoding: gzip`、原 MIME、`Vary` 及解压后逐字节一致
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/scripts/ci/tests/test_precompress_admin_web.py:24-29：`main.dart.js`、`canvaskit.wasm`、`NotoSansSC-VF.ttf` 三类均生成 gzip 变体且解压还原
  - [ ] 覆盖缺口：Wasm 在 `AdminWebConfigTest` 中只作为 404 样本出现（:167），没有"Wasm 经 gzip 协商传输"的 HTTP 用例；`canvaskit/canvaskit.wasm` 无同名 `.gz` 样本
- Assertion scope: gzip 正文小于原文件（构建期校验）且解压一致（HTTP 层校验），两类证据需合看。

#### Scenario: 客户端只接受原始编码

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:242-247：命中 `identity` 直接取原始资源、`contentEncoding` 置空
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:207-217：`@DisplayName("identity 回退：不返回压缩正文")`，断言无 `Content-Encoding` 且正文等于源字节
- Assertion scope: 无压缩头、正文为原始字节。

#### Scenario: 客户端排除某种编码

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:322-365：`acceptedEncodings` 按 q 值降序、`q=0` 排除、全部不可接受时返回空列表
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:219-229：`@DisplayName("q=0 排除 gzip：退回原始正文")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:231-238：`@DisplayName("全部编码不可接受：406 且保留 Vary")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:339-370：`acceptedEncodingsFollowQualityOrder` 覆盖 q 排序、非法 q、越界 q
- Assertion scope: 被排除编码不再被选中，全排除返回 406 且带 `Vary`。

### Requirement: 稳定资源地址重校验且缓存不阻碍版本更新

#### Scenario: 同版本条件请求

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:263-277：ETag 由正文 SHA-256 生成，`If-None-Match` 命中返回 304
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:240-260：`@DisplayName("条件请求：未变资源返回 304 且无正文，重复校验头保持一致")`
- Assertion scope: 304 无正文、ETag 与 Cache-Control 与首次一致；首次请求为完整正文。

#### Scenario: 字体目录不等于内容哈希

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:266-269：无论路径都在稳定 URL 策略下设 `Cache-Control: no-cache`，全文无 `immutable` 分支
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:194-205：字体位于 `assets/fonts/NotoSansSC-VF.ttf` 仍走协商与内容 ETag
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:135-148：断言 `Cache-Control` 不含 `immutable`
- Assertion scope: 资源目录位置不触发 immutable，字体/引擎按稳定 URL 重校验。

#### Scenario: 发布和回滚均可见

- Test/check:
  - [ ] 覆盖缺口：无跨版本（发布新镜像/回滚）的端到端验收；现有用例只覆盖单实例内同一文件的内容变化，不验证"旧入口与新资源不混用"
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:266-269：机制上每次重校验，不缓存旧入口（`no-cache` + 内容 ETag）
- Assertion scope: 仅证明"可被重校验"，未证明新旧版本不混用的发布/回滚过程。

#### Scenario: 修改内容但保留文件时间戳

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/AdminWebConfig.java:263-264：ETag 取自正文字节哈希，不读文件时间戳
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java:262-288：`@DisplayName("内容变化：即使时间戳不变，旧 ETag 也不得换回 304")`
- Assertion scope: 旧 ETag 提交后返回 200 与新正文、新 ETag。

### Requirement: 静态托管验收使用最终镜像与真实 HTTP 响应

#### Scenario: 镜像中有压缩文件但分发未启用

- Test/check:
  - [ ] 覆盖缺口：没有从最终镜像起实例、用真实 HTTP 请求断言协商结果的验收脚本；`precompress_admin_web.py:1-4` 明确声明"不声称服务端协商正确，需要 final-image HTTP acceptance"
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/scripts/precompress_admin_web.py:76-119：只校验文件与清单一致（存在 `.gz` 不等于分发启用）
- Assertion scope: 当前证据只到"文件存在且可解压"，缺失判据与 105 行要求的失败结论均未实现。

#### Scenario: 版本发布校验失败

- Test/check:
  - [ ] 覆盖缺口：无"记录资源 URL、请求编码、响应头与失败原因并阻断发布"的校验实现；Jenkinsfile 的发布后验证只有健康检查（Jenkinsfile:177-199），不涉及编码/缓存/跨版本
  - [X] scripts/ci/run_checks.py:84-85：`frontend-build` 会在压缩清单校验失败时以非零码终止
- Assertion scope: 现有阻断点仅覆盖构建期清单一致性，未覆盖发布前的 HTTP 验收。
