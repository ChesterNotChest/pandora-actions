## Why

Web 当前启动加载 17.8 MB 的完整 NotoSansSC 字体，拖慢首屏。用户要求按实际出现的字符加载分片，并在刷新时复用缓存。

## What Changes

- Web 发布阶段生成首屏字体和覆盖源字体全部字符的本地按需分片；原生 APK 保留完整字体。
- 使用 Flutter 自身补字调度，只下载实际缺字所需分片，不后台补齐整包。
- 分片使用内容版本路径和长期缓存，入口仍重校验，更新与回滚不需要清缓存。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `standard--self-contained-build`: 增加 Web 首屏字体与按需补字契约。
- `standard--backend-admin-web-hosting`: 明确内容版本字体分片的缓存行为。

## Impact

Web 构建、字体分片生成与验收、Flutter 引导配置、服务端静态缓存与相关测试。构建期新增 fontTools/Brotli；运行时不增加外部服务。
