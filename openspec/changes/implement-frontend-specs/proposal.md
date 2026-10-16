# Proposal

## Why

已有 18 份前端主规格已经确认，Flutter 工程仍为占位页。需要逐项实现两端页面、交互与公共能力，并以真实构建和行为验证确认完成。

## What Changes

- 将全部 `frontend--` 主规格落实为 Flutter 代码，每份规格由独立的官方 DeepSeek Flash DSH 代理负责。
- 统一视觉、刷新、文本溢出、路由、登录与请求状态处理；各页面按资源合同提供完整交互。
- 以规范 Requirement/Scenario 建立验收映射，完成静态分析、测试、两端发布构建和运行验证。
- 记录未决业务边界。按用户决定暂缓 API 绑定，先按页面消费需求定义数据与操作接收器，API 层干净分离，不接入 Mock 服务或演示数据。

## Capabilities

### New Capabilities

无。实现现有能力，不新增业务范围。

### Modified Capabilities

无需求变更；直接引用 `openspec/specs/frontend--*/spec.md` 及相关标准作为验收依据。`skip_specs: true` 表示无需重复需求增量，不豁免任何既有行为。

## Impact

主要修改 `pandora_actions/` 的两端页面、通用组件、入口、测试及构建配置；业务服务端不在本轮实现范围。用户提供的 `feat-ai-user` 契约已隔离核查，但随后明确 API 暂定、不接 Mock；本轮完成前端逻辑、页面交互及接收器和独立测试，API 适配与真实联调记为后续工作，不宣称已经实现。
