# Tasks

## 1. 标准条款与场景映射

- [x] 1.1 在 `standard--self-contained-build` delta 固化原生插件注册、干净工作区/cherry-pick 重建和真实系统图片选择三条要求；验证：`openspec validate harden-native-build-integrity --strict --no-interactive` 通过。
- [x] 1.2 为全部 ADDED scenario 写 `test-plan.md`：现有检查标 `[X]`，未创建的计划检查标 `[ ]`，缺口写入 Coverage note；验证：逐场景核对 `standard--self-contained-build` 的 Requirement/Scenario 均有 Test/check 与 Assertion scope。
- [x] 1.3 运行当前可用的注册表检查器单测与权限基线检查；验证：`python -m unittest discover -s scripts/ci/tests -p test_check_android_plugin_registrant.py` 通过（7 项），当前 `AndroidManifest.xml` 的广泛存储权限静态检查通过。

## Workflow follow-up

- 主规格同步（archive）成功后，按 `anvil-test-plan` 为 `standard--self-contained-build` 创建或更新主规格 `test-plan.md` sidecar；同步前不写未来主规格 sidecar。
- 不修改头像/ID 实现、Android 源码、构建脚本或 CI；不提交、不推送，等待用户审核。
