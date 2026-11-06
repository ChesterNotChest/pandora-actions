# standard--backend-containerized-deployment Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` means the named existing test/check was read and its declared assertions
match the mapping; `[ ]` means the test, mapping, or assertions are pending or unconfirmed.
Checkboxes do not record execution, pass/fail, or recency.

## Current Mapping

### Requirement: 头像存储 root 可配置且跨发布持久化

#### Scenario: 发布不丢头像

- Test/check:
  - [ ] rg -n 'AVATAR_STORAGE_ROOT|/srv/pandora/avatars|avatar_dir' Dockerfile Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置声明容器内 `/var/lib/pandora/avatars`、宿主持久目录和 bind mount；未验证实际容器重启后文件仍在。
- Coverage note: 无自动化容器/卷持久化测试；本场景不能仅凭静态文件宣称通过。

#### Scenario: dev/master 隔离

- Test/check:
  - [ ] rg -n 'avatars/(dev|master)|avatar_dir' Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置把 dev/master 映射到 `/srv/pandora/avatars/dev` 和 `/srv/pandora/avatars/master`；未执行双环境运行验证。
- Coverage note: 无运行时隔离测试。

#### Scenario: 目录不可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::storageWriteFailureKeepsOldAvatar
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::unwritableRootFailsWithoutTempFallback（planned, 未创建）
- Assertion scope: 存储写入异常时旧头像和旧路径保持不变；服务层不会把异常当成成功。
- Coverage note: 只覆盖写入阶段异常，没有覆盖 root 不存在/不可创建、运行用户无权限或“禁止回退临时目录”的配置层行为。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

#### Scenario: 首次部署创建目录

- Test/check:
  - [ ] rg -n 'mkdir -p|chown 100:101|chmod 700' deploy/init-ecs.sh
- Assertion scope: 脚本静态包含创建 dev/master 目录并设置属主/权限；未在目标宿主执行。
- Coverage note: 无脚本执行或目录权限验收测试。

#### Scenario: 重复部署

- Test/check:
  - [ ] rg -n 'mkdir -p|chown|chmod|rm -rf' deploy/init-ecs.sh Jenkinsfile
- Assertion scope: 脚本只创建/校正目录，不含递归删除；未在已有头像文件上执行验证。
- Coverage note: 无“已有文件内容不变”的执行证据。

#### Scenario: 备份与恢复

- Test/check:
  - [ ] rg -n '备份|恢复|avatars-backup|chown -R' deploy/avatar-storage.md deploy/init-ecs.sh
- Assertion scope: 文档要求数据库与头像目录成对备份、恢复目录权限后再启动；未执行备份/恢复演练。
- Coverage note: 仅文档级证据；没有恢复流程或一致性校验测试。
