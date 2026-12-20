# standard--backend-admin-web-hosting Specification

## Purpose

管理端 Web 产物如何从服务端对外提供：`/admins` 下的静态资源、预压缩分发、缓存与版本更新、单页应用深层路由的回退，以及与构建基础路径成对的约定。产物本身不进版本库。构建侧的压缩产物归 `standard--self-contained-build`，浏览器首屏传输预算与测量归 `frontend--client-entrypoints`。

## Requirements

### Requirement: 管理端 Web 产物的托管
服务端 SHALL 在 `/admins` 路径下提供管理端 Web 产物。

#### Scenario: 访问管理端根路径
- **WHEN** 浏览器访问 `http://<host>:<port>/admins`
- **THEN** 返回管理端应用的入口页面

#### Scenario: 应用正常加载
- **WHEN** 管理端入口页面在浏览器中加载完成
- **THEN** 应用界面正常渲染，无因资源路径错误导致的空白页

### Requirement: 单页应用深链回退
服务端 SHALL 将 `/admins` 下未匹配到静态文件的客户端页面路由回退至管理端入口页面，使客户端路由能够接管。`assets/`、`canvaskit/` 等资源目录及脚本、字体、Wasm 等文件请求缺失时 SHALL 返回 404，SHALL NOT 以入口 HTML 冒充资源。

#### Scenario: 直接访问深层路由
- **WHEN** 浏览器直接访问 `http://<host>:<port>/admins/<任意客户端路由>`
- **THEN** 返回管理端入口页面，且应用渲染出该路由对应的界面

#### Scenario: 页面内刷新
- **WHEN** 用户在某个深层路由页面按下浏览器刷新
- **THEN** 页面正常加载并停留在同一路由，不发生 404

#### Scenario: 静态资源不被回退
- **WHEN** 请求 `/admins/` 下真实存在的静态资源（脚本、样式、字体、图片）
- **THEN** 直接返回该资源本身，而非入口页面

#### Scenario: 静态资源确实缺失
- **WHEN** 请求不存在的 `/admins/main.dart.js`、引擎、字体或其压缩变体
- **THEN** 返回 404，不返回状态为 200 的入口 HTML，也不为该错误设置长期缓存

### Requirement: 基础路径与服务端挂载路径一致
管理端构建所使用的基础路径 SHALL 与服务端的挂载路径完全一致。

#### Scenario: 资源引用前缀正确
- **WHEN** 检查管理端页面发起的全部资源请求
- **THEN** 请求地址均以 `/admins/` 开头，且无 404

#### Scenario: 两端配置互相指认
- **WHEN** 查阅客户端构建配置与服务端托管配置
- **THEN** 两处均有注释指向对方，说明该路径必须成对修改

### Requirement: 构建产物不入版本库
管理端 Web 构建产物 SHALL NOT 提交至版本库。

#### Scenario: 产物目录被忽略
- **WHEN** 构建产物已放置到服务端的静态资源目录后执行 `git status`
- **THEN** 该产物目录不出现在未追踪文件列表中

### Requirement: 预压缩资源按 HTTP 内容编码协商分发

服务端 SHALL 在原资源 URL 下按 `Accept-Encoding` 选择随包发布的压缩变体，至少支持 gzip；客户端权重相同时优先使用可接受的 Brotli 变体。返回压缩正文时 SHALL 设置匹配的 `Content-Encoding`、原资源的 MIME 类型及包含 `Accept-Encoding` 的 `Vary`；原始响应同样保留该 `Vary`。SHALL NOT 仅把 `.gz` 文件放入镜像、返回 ZIP/JAR 内压缩内容或让前端自行解压就视为完成。

协商 SHALL 尊重编码权重和 `q=0`；允许 identity 且无可接受变体时返回原文件。预压缩正文 SHALL NOT 再被运行时压缩；Wasm 不因属于二进制文件而被排除。协商与错误响应仍须符合现有同源路径及深链规则。

#### Scenario: 三类大资源实际经过压缩传输
- **WHEN** 对 JS、CanvasKit Wasm 和 NotoSansSC 字体发起无 Range 的完整 GET，声明接受 gzip
- **THEN** 返回 gzip 编码正文及正确 MIME、Vary；传输正文小于原文件，解压后逐字节一致

#### Scenario: 客户端只接受原始编码
- **WHEN** 请求携带 `Accept-Encoding: identity`
- **THEN** 返回原文件且无压缩 Content-Encoding，不把压缩字节当作原文件发送

#### Scenario: 客户端排除某种编码
- **WHEN** 请求以 `q=0` 排除 gzip 或 Brotli
- **THEN** 不选择被排除的变体；按其余可接受编码响应，全部不接受时返回 406

### Requirement: 稳定资源地址重校验且缓存不阻碍版本更新

未带内容哈希的稳定 URL SHALL 返回 `Cache-Control: no-cache` 与由内容变化决定的 ETag，涵盖入口 HTML、SPA 回退、引导脚本、稳定清单及仍使用稳定地址的字体和图标；主程序、每个代码分块与引擎配套文件仅在实际内容哈希URL及引用校验通过后使用下述长期缓存，不再把已哈希对象归入稳定集合；SHALL NOT 对上述未带内容哈希的稳定 URL 使用 immutable，也 SHALL NOT 仅按目录名认定其已版本化。不同编码的校验标识 SHALL 符合 HTTP 校验语义；内容改变即使时间戳未变也须判为改变。

仅当 URL 含实际内容哈希、内容改变必换 URL，且构建引用链全部匹配时，才 SHALL 使用 `public, max-age=31536000, immutable`。缓存旧入口、Service Worker 或代理 SHALL NOT 让更新与回滚必须依赖用户手动清缓存；本要求仅适用于静态资源，不放宽 API 或用户数据的缓存规则。

#### Scenario: 同版本条件请求
- **WHEN** 客户端对未改变的稳定资源携带上次 ETag 发起条件 GET
- **THEN** 返回 304 且不发送正文，客户端复用原资源；首次无缓存请求仍能取得完整正文

#### Scenario: 字体目录不等于内容哈希
- **WHEN** 访问仍为稳定 URL 的 `assets/fonts/MaterialIcons-Regular.otf`、`assets/packages/cupertino_icons/assets/CupertinoIcons.ttf` 或 `assets/FontManifest.json`
- **THEN** 采用稳定 URL 重校验策略，不因它们位于资源目录就设置 immutable

#### Scenario: 发布和回滚均可见
- **WHEN** 浏览器已缓存旧版本，随后发布新镜像或回滚，并正常重新进入管理端
- **THEN** 取得当前镜像的入口和相匹配资源，无需手动清缓存；内容变化返回 200，未变资源可返回 304，不出现新旧引用混用

#### Scenario: 修改内容但保留文件时间戳
- **WHEN** 两版资源时间戳相同而字节不同，客户端提交旧版 ETag
- **THEN** 返回新正文而非错误的 304

### Requirement: 内容版本静态资源直接复用浏览器缓存

服务端 SHALL 对实际内容哈希路径下的引擎及配套文件、代码分块与字体返回 public, max-age=31536000, immutable，并保持Vary、编码及MIME正确。稳定入口及清单继续重校验，业务API和私有图片不套用该公共策略。正常暖加载 SHALL 在缓存仍有效时直接复用内容版本资源，既不重下载也不强制向服务器逐项重校验；缓存被驱逐时允许重新取得。

#### Scenario: 已缓存引擎和页面分块不再联网
- **WHEN** 浏览器已完成本版本资源下载并在有效缓存条件下正常再次打开页面
- **THEN** 内容版本引擎、字体与页面分块从浏览器缓存复用，没有对应正文传输或强制条件请求；入口仍检查当前版本

#### Scenario: 新版本回滚及旧分块缺失
- **WHEN** 发布或回滚后普通刷新，或尚在全量准备的旧文档请求已下线的旧代码分块
- **THEN** 刷新取得同一版本引用链且无需手动清缓存；缺失文件真实返回404且无长期缓存，准备关口明确失败并允许重试或普通刷新取得新入口，不提前展示业务页，不以HTML或新版同名内容冒充旧分块

#### Scenario: 静态缓存不泄露私有内容
- **WHEN** 访问业务API、头像或不存在的版本资源
- **THEN** API和头像维持原授权与缓存合同，缺失资源不设长期成功缓存，静态预取不建立业务数据旁路

### Requirement: 静态托管验收使用最终镜像与真实 HTTP 响应

发布校验 SHALL 从最终服务端镜像启动的实例读取入口、JS、Wasm 与字体，检查编码协商、MIME、Vary、解压一致性、ETag 条件请求、缺失资源及跨版本更新。SHALL NOT 以本机静态目录、构建日志、HEAD 或 Range 请求代替完整传输验证；任一不符 SHALL 阻断该版本发布。

协议依据为 [Spring 静态资源支持](https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-config/static-resources.html)与 [HTTP 缓存规范](https://www.rfc-editor.org/rfc/rfc9111.html)。框架提供相关能力不表示本项目已接入。

#### Scenario: 镜像中有压缩文件但分发未启用
- **WHEN** 镜像包含 `.gz`，实际协商 GET 却始终返回原始 JS、Wasm 或字体
- **THEN** 校验失败，不能以文件存在或 JAR 自身已压缩判为通过

#### Scenario: 版本发布校验失败
- **WHEN** 编码、缓存或新旧版本加载中的任一校验不符
- **THEN** 阻断后续发布并记录资源 URL、请求编码、响应头与失败原因，不宣称性能要求已满足

### Requirement: 内容版本字体分片复用缓存

字体分片 SHALL 使用由实际分片内容决定的版本路径，成功响应 SHALL 使用 public, max-age=31536000, immutable；缺失分片 SHALL 返回无长期缓存的 404。入口和稳定字体 URL SHALL 继续重校验；字体变化 SHALL 生成新版本路径，普通刷新 SHALL 复用未变字体正文，发布及回滚 SHALL 不需要手动清缓存。

#### Scenario: 刷新复用已加载分片
- **WHEN** 同一浏览器已经加载字体分片后普通刷新并显示相同文字
- **THEN** 已缓存分片不重复传输正文，稳定字体可通过 ETag 返回 304

#### Scenario: 字体更新与缺失分片
- **WHEN** 字体分片内容更新、回滚或请求不存在的版本路径
- **THEN** 更新后的入口引用匹配的新版本，回滚引用旧版本；不存在的分片返回 404 且不设置 immutable

## CodeArts 关联

尚未录入及同步：预压缩资源协商分发、缓存与版本更新、缺失资源不回退、最终镜像 HTTP 验收。以下既有链接不表示已覆盖这些新增要求。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 内容版本字体分片复用缓存、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库、稳定资源地址重校验且缓存不阻碍版本更新、管理端 Web 产物的托管、静态托管验收使用最终镜像与真实 HTTP 响应、预压缩资源按 HTTP 内容编码协商分发 |
| 公共能力 | Feature | [71163414 管理端产物托管](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163414) | 内容版本字体分片复用缓存、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库、稳定资源地址重校验且缓存不阻碍版本更新、管理端 Web 产物的托管、静态托管验收使用最终镜像与真实 HTTP 响应、预压缩资源按 HTTP 内容编码协商分发 |
| 公共能力 | Story | [71163415 管理端托管、深链回退与路径一致](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163415) | 单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库、管理端 Web 产物的托管 |
| 公共能力 | Story | [71305942 管理端静态资源编码与缓存](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305942) | 预压缩资源按 HTTP 内容编码协商分发、稳定资源地址重校验且缓存不阻碍版本更新、静态托管验收使用最终镜像与真实 HTTP 响应、内容版本字体分片复用缓存 |
