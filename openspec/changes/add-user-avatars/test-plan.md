# Test Plan

仅记录场景到测试入口的映射，不含执行结果或通过结论。

## 后端

| 规格场景 | 测试入口 |
|---|---|
| 首次上传生成受控路径；客户端不能提交路径 | `AvatarServiceTest.uploadsOwnAvatar`、`AvatarServiceTest.clientCannotChoosePath` |
| 未设置头像 / 头像 URL 为空 | `AvatarServiceTest.missingAvatarIsNotFound`、`UserControllerTest.avatarUrlIsExposedWithoutStoragePath` |
| PNG/JPEG 合法上传、伪 MIME、GIF、超 2 MiB、过小/过大尺寸 | `AvatarImageNormalizerTest`、`AvatarServiceTest.invalidImageDoesNotChangeAvatar`、`AvatarHttpTest.fakeImageReturnsFieldValidation` |
| 本人上传且无审核态 | `AvatarHttpTest.uploadsOwnAvatarOverHttp`、`AvatarServiceTest.uploadsOwnAvatar` |
| 有查看权限读取、无权限 403、未认证 401、无头像/缺文件 404 | `AvatarServiceTest.deniedViewCannotRead`、`AvatarHttpTest.readsAvatarWithAuthenticationAndEtag`、`AvatarHttpTest.unauthenticatedIsRejected`、`AvatarHttpTest.missingAvatarReturnsNotFound` |
| 路径穿越、绝对路径、跨用户路径 | `AvatarStorageTest.rejectsTraversalAndCrossUser`、`AvatarServiceTest.traversalPathIsNotFound`、`AvatarServiceTest.crossUserPathIsNotFound` |
| 数据库失败/磁盘写失败保留旧值，回滚删新文件 | `AvatarServiceTest.failedDatabaseWriteKeepsOldAvatarAndCompensatesNewFile`、`AvatarServiceTest.storageWriteFailureKeepsOldAvatar`、`AvatarServiceTest.transactionCommitControlsOldFileCleanup` |
| 头像 URL 不泄露 storage 路径 | `AvatarStorageTest.urlDoesNotLeakStorageRoot`、`UserControllerTest.avatarUrlIsExposedWithoutStoragePath` |
| 缺少 multipart `file` 返回字段校验而非 500 | `AvatarHttpTest.missingFileReturnsFieldValidation` |
| Springdoc 保留 `TO_BE_CLOSED`、`initialTagIds`、明确头像路径与 DTO 字段 | `TaskCloseContractTest.contractIncludesClosureStateAndReviewSemantics` |

## 前端

| 规格场景 | 测试入口 |
|---|---|
| 点击「我的」现有头像直接选图，不经过资料编辑表单 | `profile_avatar_test.dart`「概览现有头像直接选图并立即生效」 |
| 选图后预览、立即上传、成功即时生效、无审核态 | 同上；`ProfileApiRepository.uploadOwnAvatar` / `AvatarApiRepository` 缓存行为由 `avatar_api_repository_test.dart` 覆盖 |
| 客户端 2 MiB/PNG/JPEG 预检，不合法不调用上传 | `profile_avatar_test.dart`「客户端预检」、`avatar_rules_test.dart` |
| 失败保留旧头像、清预览、可重试；取消选图不变 | `profile_avatar_test.dart`「上传中显示本地预览」「取消选择」「选图器异常」 |
| 上传中重复点击只提交一次 | `profile_avatar_test.dart`「上传进行中重复点击」、`profile_avatar_controller_test.dart`「上传进行中拒绝重复提交」 |
| 认证字节读取、文字回退、刷新 | `user_avatar_test.dart`、`backend_api_avatar_test.dart` |
| 人员列表复用统一头像/回退 | `people_lookup_avatar_test.dart` |
| 人员详情已有头像槽复用统一头像/回退 | `person_detail_avatar_test.dart` |
| 上传成功但回读失败不误报上传失败 | `avatar_api_repository_test.dart`「上传已成功但回读失败」 |

## 部署与契约

| 检查场景 | 入口 |
|---|---|
| 头像 root 可配置、dev/master 目录隔离、发布不删除 | `Dockerfile`、`Jenkinsfile`、`deploy/init-ecs.sh`、`deploy/avatar-storage.md` 人工核对 |
| 备份/恢复需成对覆盖数据库与头像目录 | `deploy/avatar-storage.md` 人工核对 |
| 两份契约快照一致且保留标签/头像字段 | `scripts/ci/tests/test_contract.py::test_integrated_contract_keeps_tag_and_avatar_surfaces` |
| 实际 Springdoc 契约导出 | `TaskCloseContractTest` 写入 `target/task-close-openapi.json` |
| 生成客户端后 raw Bearer 二进制/multipart API 仍可用 | `backend_api_avatar_test.dart`、`avatar_api_repository_test.dart`；不切换 generated 二进制读取 |
