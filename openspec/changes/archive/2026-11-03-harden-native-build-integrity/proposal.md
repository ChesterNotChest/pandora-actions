# Proposal

## Why

本次 Android APK 事故已证明：构建成功不等于原生能力可用。干净工作区或 cherry-pick 后若缺少依赖解析和 Flutter 官方生成的插件注册表，APK 仍可编译，但系统图片选择等插件会在运行时缺失，现有 `standard--self-contained-build` 尚未覆盖这类原生构建完整性约束。

## What Changes

- 在既有 `standard--self-contained-build` 增加原生构建完整性要求：Android APK 必须包含依赖图中全部原生 Android 插件注册，禁止手写注册表或只旁路单个插件，`--no-pub` 不得作为干净工作区首条构建命令。
- 明确干净工作区与 cherry-pick 后不得假定依赖、插件注册表、构建目录或 APK 已生成；必须按锁文件重新解析并生成构建期产物。
- 明确系统图片选择能力必须在干净构建的可安装 APK 与受影响 Android 设备上验证；替身测试、截图和仅编译成功不能替代真实系统选择器验收。
- 要求使用系统/插件提供的正常 Photo Picker 流程，不为选图新增不必要的广泛存储权限，也不绑定特定 Flutter 版本或绕过系统回退。
- 本变更只固化可复用标准，不改头像/ID 实现文件，不改接口、Android 源码或现有构建脚本。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `standard--self-contained-build`: 增加原生 Android APK 插件注册、干净工作区/ cherry-pick 重建和真实系统图片选择验证要求。

## Impact

- `openspec/specs/standard--self-contained-build/spec.md`
- 对应主规格 `test-plan.md` 映射（在主规格同步后按 Anvil 流程维护）。
- 不修改 `pandora_actions/lib/**`、头像/ID 实现、Android 源码、CI 脚本或接口合同。
