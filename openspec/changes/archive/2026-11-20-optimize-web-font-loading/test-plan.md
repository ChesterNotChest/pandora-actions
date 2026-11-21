## standard--self-contained-build

### Requirement: Web 字体按实际字形需求加载

#### Scenario: 首屏与后续动态文字
- Test/check:
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web`
- Assertion scope: 真实 CanvasKit 验收页在中英浏览器语言下，首屏 WOFF2 小于 4 MiB 且可解析渲染，首屏不请求原完整字体；动态加入首屏外字符后请求同源分片并完成字体重排，100/400/700/900 字重在固定单字符格内与同一补字流程的完整源字体 WOFF2 逐像素一致；参考动态字加载前后非空且不同，单独裁取动态字区域（排除数字、ASCII、标题）的四种字重栅格必须两两不同，两组均无外部请求；等待空闲后请求数稳定，不补齐所有分片。
- Coverage note: 截图需要人工查看字形与字重，不以网络请求成功代替视觉确认。该页测试实际引擎与生成字体，业务登录页另行截图检查。

#### Scenario: 构建保留全部源字体字符
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_full_coverage_and_axes`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_native_source_unchanged`
- Assertion scope: 读取源字体、首屏字体及所有分片的 cmap 和 fvar，对比字符并集、每片可变字重轴、首屏大小；逐 SDK 候选 URL 断言其映射到的全部非首屏源字符及源字体可用的自动微调参考字均存在于该片 cmap，参考字与无映射字符属于首屏。确认源 TTF 与 pubspec 未被生成器改写。
- Coverage note: 不以此宣称真实 APK 安装验收。

#### Scenario: 不兼容映射阻断构建
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_rejects_invalid_mapping_and_missing_shard`
- Assertion scope: 非法编码、Unicode 区间不完整、字体索引越界、删除分片分别触发明确失败；构造某候选缺字或缺少自动微调参考字但全局字符并集仍完整的负例，也必须失败；构建入口在打包前调用生成及校验。


## standard--backend-admin-web-hosting

### Requirement: 内容版本字体分片复用缓存

#### Scenario: 刷新复用已加载分片
- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java::内容版本字体分片长期缓存而稳定字体重校验`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web`
- Assertion scope: 服务端测试验证真实资源响应 immutable 与稳定字体条件 GET 的 304；浏览器使用同一缓存上下文刷新验收页后复用分片正文。
- Coverage note: 浏览器使用本地验收服务，服务端框架测试和浏览器检查组合仍不代替最终部署镜像验收。

#### Scenario: 字体更新与缺失分片
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_content_version_and_bootstrap`
  - [X] `pandora_server/src/com/pandora/server/tests/AdminWebConfigTest.java::缺失内容版本字体不长期缓存`
- Assertion scope: 修改分片字节使版本校验失败；重新生成版本摘要与引导引用相符，旧内容重新生成恢复同一路径；服务端不存在分片返回 404，无 immutable。
- Coverage note: 未涵盖最终镜像之间实际发布回滚。
