## ADDED Requirements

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

## MODIFIED Requirements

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
