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

首轮直接实现既有规格。2026-10-18 用户确认界面方案后，直接修正以下主规格作为本轮验收依据：`frontend--field-journal` 的单正文与引用选择、`frontend--field-calendar` 的月跨天连接与月周仅名称、`frontend--design-language` 与 `standard--frontend-visual-style` 的保留页眉区域。主规格中的最新要求覆盖首轮旧描述；`skip_specs: true` 仅表示本变更不重复维护同文增量，不豁免已确认的主规格及其更新。

## Impact

2026-10-18 延续范围：用户现明确恢复真实 API 接入，要求合并 dev，并允许必要的逻辑与通路修复。本轮沿用本变更，增加现有 dev 业务 API 的适配和生产接线、必要认证通路、契约生成与真实联调验证。下述 API 后置说明保留首轮交付背景；本轮完成情况以 tasks 第 21 组和新增验收记录判断。禁止生产 Mock 和假成功的边界继续生效。

主要修改 `pandora_actions/` 的两端页面、通用组件、入口、测试及构建配置；业务服务端不在本轮实现范围。用户提供的 `feat-ai-user` 契约已隔离核查，但随后明确 API 暂定、不接 Mock；本轮完成前端逻辑、页面交互及接收器和独立测试，API 适配与真实联调记为后续工作，不宣称已经实现。
