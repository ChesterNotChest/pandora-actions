## Why

规格库已有 24 个 capability，命名各自为政：`code-style` 讲书写规矩，`task-management` 讲业务对象，`design-language` 讲呈现约定 —— 三个名字看不出谁是什么。规格只会越积越多，查到第二十个时这笔账更贵。

对人，代价是找不到东西；对 **Agent**，代价更重 —— Agent 没有「扫一眼目录就大概知道」的直觉，它按名字检索、按名字决定要不要读。一个不含门类的名字，等于没有指示。

本次立一条规则：**新增的 capability 必须带门类前缀**。

### 为什么只录规范、不动存量

既有 24 个改名，会同时触及规格正文里的互相引用、`QUESTIONS.md`、`Dockerfile`、`.env.example` 与钩子注释里的路径 —— 那是一件独立的事，须各自可复核。本次只立规矩。

## What Changes

- 新增 capability `procedure--spec-naming`：四个门类前缀的取名规则与判定口径
- 新增 `githooks/pre-commit`：拒绝新增的无前缀 capability，并在拒绝信息里带上改法
- 不修改任何既有 capability，不重命名任何既有目录

### 明确的非目标

- **不迁移存量 24 个 capability** —— 见 `design.md` D2
- **不给 `openspec/changes/archive/` 下的历史改名** —— 存档是记录，记录不追改
- **不校验存量正文的修改** —— 否则钩子从启用当日起拒绝一切提交

## Capabilities

### New Capabilities

- `procedure--spec-naming`: 新增 capability 的门类前缀命名规则、四个门类各自的管辖、页面规格的判定口径，以及规则的钩子执行与引导信息

### Modified Capabilities

无。

## Impact

- **新增文件**：`githooks/pre-commit`
- **新增 capability**：`procedure--spec-naming`（本 capability 自身即带前缀，是规则的第一例）
- **对提议者生效**：此后新增 capability 若不带四类前缀之一，提交被拒
- **对存量无影响**：24 个既有 capability 保持原名，正文照常可改

## 风险

| 风险 | 缓解 |
|---|---|
| 新规则只覆盖增量，规格库长期处于「两种命名并存」的状态 | 这是有意的取舍（`design.md` D2）。迁移作为独立变更，届时一次性完成 |
| 门类边界存在判不准的情形（如同时约束两端的 `self-contained-build`） | 表里给出 `standard--` 作为兜底：跨两端或不属于任一端即归此类，不留无处可归的名字 |
| 钩子误伤：把存量正文的修改当成新增 | 只认「spec.md 被**新增**」，修改与重命名均不触发；并有四条验证项覆盖 |
