# Verification

日期：2026-10-29。范围：`add-user-avatars` 前后端、认证读取、替换补偿、容器持久化方案。未提交、未推送、未修改远端。

## 结果摘要

- 后端头像/用户合同测试：37 项通过，0 失败（退出码 0）。
- 受影响 SQLite 用户夹具：21 项通过，0 失败（退出码 0）。
- 合并最终复跑（上述 9 个后端测试类）：58 项通过，0 失败（退出码 0）。
- 前端全量测试（契约生成前）：2798 项通过，0 失败（退出码 0）。
- 本次新增头像专项前端测试：30 项通过，0 失败。
- 前端 Web release 构建：`flutter build web --no-pub --release -t lib/main_field.dart` 退出码 0，`build/web` 生成成功。
- `TaskCloseContractTest,AvatarHttpTest`：7 项通过，0 失败；实际 Springdoc 契约写出 `target/task-close-openapi.json`。
- 契约快照断言 `python -m unittest scripts.ci.tests.test_contract`：8 项通过，0 失败。
- `flutter analyze --no-pub`：**No issues found**。
- `openspec validate add-user-avatars --strict --no-interactive`：通过。
- Docker CLI 存在但 daemon 未运行，未在本机执行镜像构建/容器启动；Dockerfile、YAML、init 脚本做静态检查（`bash -n`、YAML parse）通过。

## 后端

命令：

```text
.\mvnw.cmd -q "-Dtest=AvatarImageNormalizerTest,AvatarStorageTest,AvatarServiceTest,AvatarHttpTest,UserControllerTest" test
```

结果：`AvatarImageNormalizerTest` 7、`AvatarStorageTest` 4、`AvatarServiceTest` 11、`AvatarHttpTest` 5、`UserControllerTest` 10；共 37 项，0 失败，退出码 0。

覆盖点：

- PNG/JPEG 真实格式、伪 MIME、GIF、2 MiB、16×16 下限、4096 上限；
- 本人上传无目标 id、无审核态、服务端生成 `avatars/{userId}/{uuid}.png`；
- 客户端不能提交路径；`../`、绝对路径、跨用户路径读取为 404；
- 数据库失败、磁盘写失败、事务回滚保留旧值；`afterCommit` 后才删旧文件；
- 认证缺失 401、无查看权限 403、无头像/文件缺失 404、ETag 304；
- 用户详情/列表只返回受控 `avatarUrl`，不含 `avatars/` 存储路径。

受 V38 影响的 SQLite 夹具已补 `avatar_path`（`UserSearchSqliteTest`、`UserDepartureCascadeSqliteTest`、`UserLifecycleLockSqliteTest`），随后 4 个 SQLite 用户/组织测试类 21 项通过、0 失败。

**完整后端尝试说明**：MySQL 可用时，同一共享工作区的一轮全量 surefire 报告为 128 个测试类、0 失败（含 Flyway/MySQL 启动校验）；末次重跑时本机 MySQL 已停止（`Connection refused`），且期间有并发 Maven 编译导致部分测试类文件缺失，结果 995 run / 86 errors，均属环境/并发构建，不是头像断言失败。最终以无并发的 37 项头像/用户合同测试与 21 项 SQLite 夹具测试为准；MySQL 迁移与全量回归仍应在 CI 的 MySQL 环境做最终确认。

## 前端

全量：

```text
flutter test --no-pub
```

结果：`2798` 项全部通过，退出码 0。

Web 构建验证了 `image_picker` 的 Web 插件注册。头像专项（9 个测试文件）：`30` 项通过，0 失败。覆盖：

- 「我的」概览点击现有头像直接选图并即时生效，不经过资料编辑表单；
- 上传中本地预览、失败清预览并保留旧文字头像与重试；
- 2 MiB/真实 PNG/JPEG 头预检不通过时不调用上传；
- 重复点击只上传一次、取消选图不改变状态、选图器异常可重试；
- `UserAvatar` 认证字节读取、未设置/读取失败回退、刷新与加载态；
- 人员列表与人员详情已有槽位复用统一头像和文字回退；
- `BackendApi` 头像请求带 Bearer 凭据、multipart 上传、404/错误映射；
- 上传成功但回读失败不误报上传失败。

## 截图

![我的头像成功态](evidence/profile-avatar.png)

截图由真实 Widget 渲染（430×932，内嵌字体），显示已上传头像、`点击头像更换` 提示与资料/活跃度区域。生成测试：`test/field/profile/profile_avatar_visual_test.dart`。

## 部署与 storage

- 容器内 root：`/var/lib/pandora/avatars`（Dockerfile 默认）。
- 宿主：`/srv/pandora/avatars/dev`、`/srv/pandora/avatars/master`，位于 `/opt/pandora` 发布目录和 Jenkins 工作区之外。
- 仓库 Jenkinsfile 按 `BRANCH_NAME` 映射环境目录，只 `mkdir -p`/`chown 100:101`/`chmod 700` 后 bind mount；不删除既有文件。未注入 `BRANCH_NAME` 的正式任务默认 master。
- **dev 部署限制**：依据 `openspec/changes/archive/2026-10-20-recover-interrupted-report-attempts/verification.md`，dev 使用 Jenkins 内联流水线与独立 `deploy-release.sh`，不会自动读取仓库 Jenkinsfile 的新启动参数。因此本仓库 Jenkinsfile 的头像挂载补丁只随读取它的正式流水线生效；dev 任务必须单独同步内联脚本/部署脚本，并在其 `docker run` 增加 `AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars` 与 `/srv/pandora/avatars/dev:/var/lib/pandora/avatars`。本次未修改远端任务配置。
- 备份/恢复与权限细节见 `deploy/avatar-storage.md`；数据库与头像目录必须成对备份。

## 契约导出、生成与检查（已完成）

- 使用既有 `TaskCloseContractTest`（实际 `SpringBootTest RANDOM_PORT` + SQLite test scope）从当前整合工作树导出 Springdoc，写入 `pandora_server/target/task-close-openapi.json`；本次为 57 条路径，包含 `TO_BE_CLOSED`、`initialTagIds`。
- 用 `check_contract.normalize` 同一算法剔除 `servers`，`json sort_keys=True, indent=2` 同步：
  - `pandora_server/openapi.json`
  - `pandora_actions/openapi/openapi.json`
  - 两份大小 154,480 字节、SHA256 均为 `f7c3937428a6cdad5876d2e9beb0697ce6b767a4777d1d18197891d397179e0a`，内容完全一致。
- 契约实际包含 `/api/profile/avatar`（multipart `file`）与 `/api/users/{userId}/avatar`（`image/png`），`Detail.avatarUrl`、`Summary.avatarUrl`、`AvatarUpload.avatarUrl` 均存在；`TaskCreateRequest.initialTagIds`、`JournalWrite.initialTagIds` 保留。
- `dart run build_runner build` 从同步后的契约重新生成，实际改动 4 个生成文件：`openapi.swagger.dart`、`openapi.swagger.g.dart`、`openapi.swagger.chopper.dart`、`openapi.enums.swagger.dart`。未手改 generated。
- 生成后导出 DTO 带 `avatarUrl`；上传方法 `apiProfileAvatarPost` 存在。生成器把头像 GET 生成为 `Future<Response<String>>`，不能表达二进制，故**继续使用**现有 `BackendApi.fetchAvatar`/`uploadOwnAvatar` raw API，不强切 generated。
- raw Bearer 二进制/multipart 验证：`backend_api_avatar_test.dart` 4 项、`avatar_api_repository_test.dart` 6 项，共 10 项通过；`AvatarHttpTest` 6 项通过（含缺 file 的 400 校验）。
- 新增契约断言 `scripts/ci/tests/test_contract.py::test_integrated_contract_keeps_tag_and_avatar_surfaces`，校验两份快照一致、标签字段、`TO_BE_CLOSED`、两条头像路由、multipart/PNG 与三个 DTO 字段；8 项契约单测通过。
- **未运行** `scripts/ci/check_contract.py` 的端到端 MySQL 路径（本机无 CI MySQL）；其 `normalize`/`compare` 逻辑已用于本次同步并由上述单测覆盖。CI 仍需在独立 MySQL 环境执行完整 `check_contract`。

场景到测试入口的映射见 `test-plan.md`（只列映射，不含结果）。

## 协调与保护

- 未修改 `TaskService`、`TagRepository`、`TaskCreateRequest`、`TagTarget`、`TaskDraft`、`FieldTaskCreatePage`、周日历代码。
- 未修改 Q2 初始标签源码/测试；按父代理授权补齐最终契约快照与 generated Dart，`initialTagIds` 与 `TO_BE_CLOSED` 均保留。
- 人员详情只把 `_identity` 的已有头像槽换成 `UserAvatar`；保留了同文件中已有的任务行 `tileColor` 变更，未触碰 Q1 的月溢出颜色位置。
- 当前 HEAD 为 `8f4ca23`；父代理已提交 Q2=`731c41f`、日历=`8f4ca23`，Q4 仍未提交。本代理未提交、未推送、未做任何远端修改。
