# backend--tag Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 标签定义与 HEX 颜色持久化

#### Scenario: 自选颜色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::targetResponsesIncludeFreshOrderedTags`
- Assertion scope: 创建时颜色转大写；任务和日志均可引用同一标签定义。

#### Scenario: 非法颜色

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
- Assertion scope: 颜色名和八位 HEX 创建请求返回 400。
- Coverage note: 缺少井号、非法十六进制及被拒绝后原标签不变尚未在该测试中断言。

#### Scenario: 创建和改名不得同名

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::concurrentDuplicateNamesHaveExactlyOneWinner`
- Assertion scope: 去空白后的同名创建和改名返回 409；并发创建一成功一冲突，数据库仅一条有效记录。
- Coverage note: 冲突后原定义及标记不变未在这些测试中直接断言。

#### Scenario: 自身改色和已删除名称复用

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::namesAreUniqueOnCreateAndRenameAndReusableAfterDeletion`
- Assertion scope: 自身同名改色成功；删除后同名创建成功。
- Coverage note: 新建后旧定义和旧标记未恢复尚未直接断言。

### Requirement: 只有创始人管理标签定义

#### Scenario: 管理员不能创建

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/TagServiceTest.java::onlyFounderManagesDefinitions`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::definitionsAreFounderOnlyAndValidated`
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::realHttpAuthenticationValidationAndAuthorOwnership`
- Assertion scope: 全部非创始人角色创建、编辑和删除返回 403；单元测试断言未触及仓储，HTTP 测试断言员工创建被拒。
- Coverage note: 数据库测试未直接断言各拒绝请求后数据不变。

### Requirement: 标签修改和删除传播到引用

#### Scenario: 删除不删目标

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java::selectionOrderSurvivesRetriesRemovalReadditionAndDefinitionChanges`
- Assertion scope: 删除日志引用的标签后，已选标签列表不再包含它，日志正文仍在。
- Coverage note: 未直接断言任务保留、标签不再可选及任务颜色重新计算。
