## 1. Web 字体生成与验证

- [X] 1.1 实现 SDK 映射解析、首屏字体与按需分片生成及逐候选覆盖验证，接入 Web 构建；运行 test_web_fonts.py。对应 standard--self-contained-build / Web 字体按实际字形需求加载 / 构建保留全部源字体字符、不兼容映射阻断构建。
- [X] 1.2 实现真实 CanvasKit 字体验收页及浏览器脚本，检查动态补字、字重、空闲不预取和截图。对应 standard--self-contained-build / Web 字体按实际字形需求加载 / 首屏与后续动态文字。

## 2. 分片缓存与发布

- [X] 2.1 实现内容版本路径缓存及缺失资源处理，运行 AdminWebConfigTest 与浏览器刷新检查。对应 standard--backend-admin-web-hosting / 内容版本字体分片复用缓存 / 刷新复用已加载分片、字体更新与缺失分片。
- [X] 2.2 更新构建说明及产物预算审计，运行正式 Web 构建、相关回归和 OpenSpec 严格验证，提供截图供用户审核。

## Workflow follow-up

- 用户截图审核通过后提交、同步主规格与测试映射、归档，推送分支并向 dev 创建 PR。

- 截图审核：用户于 2026-11-20 明确确认“通过，继续提交并创建 PR”。
