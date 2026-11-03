# Test Plan

Mapping only. `[X]` means the named test/check exists and its declared assertions were checked from test code or command; it does not mean the command ran or passed. Run results stay in test logs/CI. `[ ]` planned tests and commands are not created or confirmed unless stated.

## standard--self-contained-build

### Requirement: 原生插件注册随 Android APK 构建生成

#### Scenario: 干净工作区生成完整注册表

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_complete_registrant_passes
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_apk_with_registrant_and_picker_channel_passes
  - [ ] `python scripts/build-field-apk.py`
  - [ ] scripts/ci/tests/test_native_build_integrity.py::all_expected_plugins_are_required_in_registrant_and_apk
- Assertion scope: 完整注册表通过检查并以“1 个原生 Android 插件”报告数量；带注册记录和 image_picker Pigeon 通道的 APK 通过 `--apk` 校验；构建脚本计划串起官方 `pub get`、注册表校验、`--no-pub` 构建和 APK 校验；计划测试拟覆盖完整依赖图中全部原生插件而非单插件样本。前两项只证明检查器对单插件合成输入的行为。
- Coverage note: 现有测试只有单插件合成夹具，不能证明任意完整依赖图；`build-field-apk.py` 的 `--apk` 检查会遍历期望插件集合，但未执行；完整插件集测试尚未创建，标为 `[ ]`。

#### Scenario: 注册表缺失或遗漏插件

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_missing_registrant_fails_with_official_instruction
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_registrant_missing_a_plugin_fails
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_apk_without_plugin_registration_fails
  - [ ] scripts/ci/tests/test_native_build_integrity.py::build_gate_blocks_missing_registrant_delivery
- Assertion scope: 缺注册表时退出码为 1 并给出 `flutter pub get` 与 `--no-pub` 指引；注册表少一个原生插件时失败并指名该插件；只有 Dart 侧通道、没有原生注册记录的 APK 失败并指向插件被裁剪的风险。
- Coverage note: 三个检查器用例只证明检查器拒绝输入，未证明实际构建入口或 CI 传播失败并阻止 APK 交付；集成测试尚未创建、未执行。`build_gate_blocks_missing_registrant_delivery` 是计划中的具体定位符，当前不计为已覆盖。

#### Scenario: 干净工作区直接使用 --no-pub

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::test_missing_registrant_fails_with_official_instruction
  - [ ] scripts/ci/tests/test_native_build_integrity.py::no_pub_gate_rejects_stale_registrant
- Assertion scope: 缺注册表检查明确要求先执行官方依赖解析，并明确警告不要用 `--no-pub` 作为全新工作区首条命令；计划测试拟覆盖“注册表存在但过期”的门禁拒绝。
- Coverage note: 现有用例只覆盖缺失注册表，不覆盖过期注册表或真实构建入口拦截；对应检查尚未创建。

### Requirement: 干净工作区与 cherry-pick 后从锁定依赖重建

#### Scenario: 干净工作区首次构建

- Test/check:
  - [X] `python scripts/ci/run_checks.py frontend-android-plugin`
  - [ ] `python scripts/build-field-apk.py`
  - [ ] scripts/ci/tests/test_native_build_integrity.py::clean_worktree_rebuild_does_not_reuse_artifacts
- Assertion scope: CI 入口先执行 `flutter pub get --enforce-lockfile` 再校验注册表；构建脚本计划先解析锁定依赖再构建；计划测试拟从无 `.dart_tool`、无注册表、无 `build/` 的干净工作区执行构建并断言重新生成。命令路径已映射，但未执行。
- Coverage note: 缺少真实干净工作区的执行记录；本变更不把“命令存在”或计划测试写成“干净构建已通过”。

#### Scenario: cherry-pick 到新工作区

- Test/check:
  - [ ] scripts/ci/tests/test_native_build_integrity.py::cherry_pick_rebuild_regenerates_artifacts
- Assertion scope: 计划测试拟把提交 cherry-pick 到没有依赖解析结果和构建产物的新工作区，执行标准构建并断言按锁文件和源码重新生成注册表与产物，不复用原工作区缓存。该测试尚未创建，不能宣称当前已覆盖。
- Coverage note: 没有现成的 cherry-pick 干净构建检查；需要新建计划测试或等价人工验证，当前未执行。

#### Scenario: 锁文件或依赖变化

- Test/check:
  - [X] `cd pandora_actions && flutter pub get --enforce-lockfile`
  - [ ] scripts/ci/tests/test_native_build_integrity.py::lockfile_change_rejects_stale_registrant_and_apk
- Assertion scope: `--enforce-lockfile` 强制依赖解析与锁文件一致；计划测试拟变更锁文件/插件声明后重建，并断言旧注册表或旧 APK 被拒绝。当前只映射了解析命令，未实际变更锁文件，也未验证过期产物拒绝。
- Coverage note: 过期注册表/APK 拒绝尚无对应检查，计划测试尚未创建；现有检查器只看当前注册表和实际 APK，不能替代变更前后对比。

### Requirement: 系统图片选择能力经真实 APK 验证

#### Scenario: 真机打开并返回图片

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::头像本身是唯一入口并打开选图
  - [ ] `adb install -r pandora_actions/build/app/outputs/flutter-apk/app-release.apk`
- Assertion scope: Widget 用例断言点击头像恰好调用一次选图入口且不进入资料编辑表单；该用例不模拟系统选择器返回，也不验证后续上传。`adb install` 只计划安装 APK，不验证系统选择器窗口。
- Coverage note: 系统选择器真实打开、选择、返回图片并完成上传没有自动化检查，也未在设备上执行；截图、替身和仅编译成功不能替代。该 THEN 尚未覆盖。

#### Scenario: 取消或系统回退

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::取消选择不改变头像、不报错
  - [X] pandora_actions/test/shared/avatar_picker_test.dart::pickerErrorCodesMapToRecoverableMessages
- Assertion scope: Widget 用例断言取消后头像不变、不报错且上传调用为 0；适配器用例断言选图错误码映射为可恢复文案。两者都不覆盖系统回退或运行时权限提示。
- Coverage note: 系统无 Photo Picker 时的回退、应用不崩溃、无额外存储权限提示均无自动化检查，也未设备实测；该部分 THEN 尚未覆盖。

#### Scenario: 权限保持最小化

- Test/check:
  - [X] `python -c "from pathlib import Path; text=Path('pandora_actions/android/app/src/main/AndroidManifest.xml').read_text(encoding='utf-8'); bad=[p for p in ('READ_MEDIA_IMAGES','READ_EXTERNAL_STORAGE','WRITE_EXTERNAL_STORAGE') if p in text]; raise SystemExit(1 if bad else 0)"`
- Assertion scope: 当前入库 AndroidManifest 不包含上述三项广泛存储权限；该命令只检查单文件文本，不证明合并后的清单、插件间接权限或运行时授权行为。
- Coverage note: 正常 Photo Picker 由系统选择结果授予媒体访问这一 THEN 没有对应断言；只有当前仅声明 INTERNET 基线的清单局部静态检查。未来其他功能合理需要权限时应重新审查本映射，不能把该命令解释为全应用永久禁用这些权限。
