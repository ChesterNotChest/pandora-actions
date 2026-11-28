# backend--tag Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 标签定义与 HEX 颜色持久化

#### Scenario: 自选颜色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::targetResponsesIncludeFreshOrderedTags`
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::founderManagesDefinitions
- Assertion scope: 创建时颜色转大写；任务和日志均可引用同一标签定义。Service 用例确认创建返回修剪后的名称和 HEX 颜色，改名改色后读回新名称及颜色。

#### Scenario: 非法颜色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
- Assertion scope: 颜色名、八位 HEX、缺少井号与非法十六进制创建请求均返回 400，且标签总数不变。更新传非法 HEX 也返回 400，真实 MySQL 中目标标签的原名称和颜色保持。

#### Scenario: 创建和改名不得同名

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::concurrentDuplicateNamesHaveExactlyOneWinner`
- Assertion scope: 去空白后的同名创建和改名返回 409，冲突后原标签名称/颜色与已选关系不变；并发创建一成功一冲突，数据库仅一条有效记录。
- Coverage note: 并发用例未逐个断言冲突方不修改原定义。

#### Scenario: 自身改色和已删除名称复用

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
- Assertion scope: 自身同名改色成功且颜色写入新值；删除后同名创建得到新 tag_id，旧定义仍为 disabled，旧标记关系不再有效，不恢复旧定义或旧标记。

### Requirement: 只有创始人管理标签定义

#### Scenario: 管理员不能创建

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::onlyFounderManagesDefinitions`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::realHttpAuthenticationValidationAndAuthorOwnership`
- Assertion scope: 全部非创始人角色创建、编辑和删除返回 403；单元测试断言未触及仓储，HTTP 测试断言员工创建被拒。
- Coverage note: MySQL 角色循环只断言 403，数据不变的断言来自 TagServiceTest 的 `verifyNoInteractions(repository)`。

### Requirement: 标签修改和删除传播到引用

#### Scenario: 删除不删目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges`
  - [X] pandora_server/src/com/pandora/server/tests/TagTest/TagServiceTest.java::founderManagesDefinitions
- Assertion scope: 删除标签后已选标签列表不再包含它，日志正文与任务名称仍存在，任务与日志的目标读取均保留；任务标签投影为空。Service 用例同时验证标签实体停用并请求仓储停用其引用。
- Coverage note: 任务颜色重算（下一个有效标签或中性色）属客户端展示投影，后端未暴露颜色字段，未在此断言。
