# Tasks

## 1. 上传入口 multipart 形状校验

- [X] 1.1 在 controller 包新增共享 multipart 文件部分校验辅助，按 `fix-security-file-boundaries/design.md` 固定顺序接入 `AvatarController#uploadOwn` 与 `EmployeeContractController#upload`：保留必填 `@RequestPart("file")`，绑定成功后先执行 `permissions.currentActor(token)`，再由 helper 拒绝重复同名/额外/多文件部分并抛 `ApiException.validation("file", "仅支持上传单个 file 文件部分")`，通过后才调用既有 Service；确认缺失/错名仍由现有 `MissingServletRequestPartException`/`handleMissingPart` 返回 400、字段文案与头像不写 OSS/用户记录不变；验证 `mvn -f pandora_server/pom.xml -DskipTests test-compile` 通过。
- [X] 1.2 更新 `pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::duplicateAndMultipleFilePartsRejected` 与 `avatarResponsesSetNosniff`，覆盖 `backend--user` 的 Requirement「头像上传只接受单个文件部分」Scenario「缺失或错误字段名沿用绑定失败」「重复或多余文件部分在认证后被拒绝」以及 Requirement「头像响应禁止 MIME 嗅探」Scenario「头像 200 与 304 响应带 nosniff」：缺失/错名与重复同名/`file`+其他文件字段返回 400 `VALIDATION_FAILED`/`fields.file`、无 OSS 写入/旧头像 Key 与用户记录不变、响应不含对象 Key/存储路径、无效令牌返回 401 且不写入；200/304 均含 `X-Content-Type-Options: nosniff`、`Cache-Control` 含 private/no-cache、304 无正文且保留 ETag；运行 `mvn -f pandora_server/pom.xml -Dtest=AvatarHttpTest test` 通过。
- [X] 1.3 更新 `pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::duplicateAndMultipleFilePartsRejected`，覆盖 `backend--employee-contract` 的 Requirement「合同上传只接受单个文件部分」Scenario「缺失或错误字段名沿用绑定失败」「重复或多余文件部分在认证后被拒绝」：缺失/错名、重复同名与 `file`+其他文件字段返回 400 `VALIDATION_FAILED`/`fields.file`，无新 OSS 对象/上传凭据/成功审计/合同记录，响应不含 `uploadReceipt`/对象 Key；无效令牌返回 401 且不写入，已认证非管理员畸形请求返回 400 且不写入；运行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=EmployeeContractHttpTest test` 通过。

## 2. 下载响应头与回归验证

- [X] 2.1 在 `AvatarController#read`（200 与 304 分支）和 `EmployeeContractController#attachment` 的成功响应设置 `X-Content-Type-Options: nosniff`，保留既有 Content-Type、Content-Disposition、Cache-Control、ETag 与 StreamingResponseBody 行为；确认 `backend--user` Requirement「头像响应禁止 MIME 嗅探」Scenario「头像 200 与 304 响应带 nosniff」与 `backend--employee-contract` Requirement「合同附件下载响应禁止 MIME 嗅探」Scenario「合同附件下载带 nosniff 与受控响应头」以及既有认证/权限/不存在负向用例全部通过。
- [X] 2.2 在隔离 MySQL 测试库运行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest,EmployeeContractHttpTest,EmployeeContractHttpUploadTest,AvatarHttpTest test`验证 FILE-09、FILE-11 及真实端口大小边界不回归；运行 `openspec validate fix-security-file-boundaries --strict` 通过，核对仅修改本变更相关控制器/辅助类/测试文件。
  - 执行记录：已将本分支 rebase 到 `origin/dev`（`6e5ce3f9`，含 `tests/SecurityTest/SecurityFileTest.java`），确认 dev 新增文件与本变更 7 个改动文件无重叠。按任务 2.2 原命令运行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest,EmployeeContractHttpTest,EmployeeContractHttpUploadTest,AvatarHttpTest test`：32 条全部通过（SecurityFileTest 11 + 合同 HTTP 7 + 合同真实端口 1 + 头像 HTTP 13），其中 `file09SizeAndMultipartBoundaries`（重复/多文件部分 400 且不写 OSS/DB）与 `file11DownloadHeadersAndDisguisedContent`（头像 200 与合同附件 nosniff）端到端通过。合同附件 nosniff 另由 `EmployeeContractHttpTest#historicalDownloadNameAndBytes` 断言。隔离库为任务专用临时库 `pandora_test_filebound_review_*`，经 `scripts/ci/prepare_database.py` 离线迁移准备，验证后已删除，未触碰 dev/prod 数据。`openspec validate fix-security-file-boundaries --strict` 通过，`git diff --check` 通过。因本机 JaCoCo agent 启动崩溃（路径含非 ASCII 字符），测试以 `-DargLine=` 跳过 agent 运行，不影响断言结果。

## Workflow follow-up

- 按官方 `openspec-verify-change` 流程核对实现完成度、正确性与计划一致性。
- 在实现与验证证据经确认后，按仓库流程同步/归档 `fix-security-file-boundaries`，并保留复审记录。
- 不修改头像/合同既有权限、格式、大小、凭据与 OSS 存储规则；如发现新缺陷另建修复 Change。
