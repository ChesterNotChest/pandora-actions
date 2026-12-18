# standard--code-style Specification

## Purpose

仓库级的提交、脚本与业务规格书写规范：提交信息的内容与格式、保证规范生效的 Git 钩子、脚本入库时的换行与执行位，后端业务按表、前端业务按页面的 SPEC 粒度，以及后端领域目录与业务规格的对应关系。非业务规格保持既有边界；业务规格按分工逐批迁移。Java 或 Dart 源码的缩进与排版保持既有约定；仓库布局与忽略规则引用 `standard--repo-layout`。

## Requirements

### Requirement: 提交信息禁止署名尾注

提交信息 SHALL NOT 包含任何形式的署名或生成标记。提交的作者身份 SHALL 只有实际提交者本人。

工具参与编写代码不改变提交的作者归属；把工具写进提交信息，等于把不属于提交者的身份混入项目历史。

#### Scenario: 无协作者尾注
- **WHEN** 检查任一提交的完整信息
- **THEN** 不包含 `Co-Authored-By:` 形式的尾注

#### Scenario: 无生成工具标记
- **WHEN** 检查任一提交的完整信息
- **THEN** 不包含任何标明「由某工具生成」的文本或图标

#### Scenario: 修正既有提交
- **WHEN** 检查仓库中全部提交
- **THEN** 无一包含上述两类内容

### Requirement: 提交信息采用条目式格式

提交信息 SHALL 由若干行条目组成，每行描述一条变更。每行的格式为：

```
- <关键字> <中文短句>
```

即：连字符、空格、大写英文关键字、空格、中文短句。

#### Scenario: 每行符合条目格式
- **WHEN** 检查提交信息中的每一行
- **THEN** 每行均以「连字符 + 空格 + 大写英文关键字 + 空格」开头，后接中文短句

#### Scenario: 关键字在允许集合内
- **WHEN** 检查条目使用的关键字
- **THEN** 关键字为 `NEW`（新增）、`AMEND`（修改既有行为或结构）、`FIX`（修复缺陷）**三者之一**，不得自造

#### Scenario: 每条自足可读
- **WHEN** 单独阅读任一条目，不参考其它条目
- **THEN** 能读出这次改动做了什么

#### Scenario: 不出现无信息量的条目
- **WHEN** 检查条目内容
- **THEN** 不存在「更新了若干文件」「修复了若干问题」这类无法据此判断改动内容的条目

#### Scenario: 技术名词保留原文
- **WHEN** 条目涉及函数名、字段名、枚举值等标识符
- **THEN** 该标识符保持原样，不被翻译或意译

### Requirement: 规范由入库的钩子执行

上述两条 SHALL 由一个**入版本控制**的 git 钩子执行，SHALL NOT 只靠约定或只存在于 `.git/hooks/`。

钩子 SHALL 能真正拒绝不合规的提交，而 SHALL NOT 只打印提示后放行 —— 一个放行的钩子比没有钩子更坏：它让人以为规矩有人守。

#### Scenario: 钩子在仓库内
- **WHEN** 检查仓库内容
- **THEN** 存在 `githooks/` 目录且其内容被版本控制，而不是只有 `.git/hooks/` 里的一份本地副本

#### Scenario: 启用方式
- **WHEN** 新克隆一份仓库
- **THEN** 执行一次 `git config core.hooksPath githooks` 即可启用，无需手工拷贝文件

#### Scenario: 不合规的提交被拒
- **WHEN** 提交信息不符合条目格式、用了集合外的关键字、或含署名尾注
- **THEN** 提交被拒绝，且不产生提交

#### Scenario: 合并提交不受阻
- **WHEN** 进行合并（信息由 git 生成，不适用本约定）
- **THEN** 钩子放行

> ⚠️ `core.hooksPath` 是**替换**而非叠加：一旦设置，`.git/hooks/` 完全不再被读。故钩子必须在仓库里有一份，否则每人手里一份副本、改了一处别人拿不到 —— 这条正是本要求存在的原因。

### Requirement: 脚本以 LF 检出并带执行位

入库的 shell 脚本 SHALL 以 LF 换行检出，SHALL 带可执行位。

Windows 上 `core.filemode` 为 false，git **不跟踪执行位** —— 本地 `chmod +x` 有效，入库后仍是 `100644`，Linux 上（CI 与部署）执行即报 `Permission denied`（exit 126）。故执行位 SHALL 显式补：

```bash
git add <脚本>
git update-index --chmod=+x <脚本>
```

核对：`git ls-files -s <脚本>` 应为 `100755`。

#### Scenario: 脚本的执行位正确
- **WHEN** 检查仓库中全部 `.sh` 与钩子脚本的执行位
- **THEN** 均为 `100755`，不存在 `100644`

#### Scenario: 钩子的换行符正确
- **WHEN** 检查 `githooks/` 下文件
- **THEN** 以 LF 检出 —— 钩子没有扩展名，`.gitattributes` 中针对 `*.sh` 的那条规则覆盖不到它，须另有规则

#### Scenario: 换行符不符时的症状可辨认
- **WHEN** 一个以 CRLF 检出的脚本在 POSIX 环境下被直接执行
- **THEN** 报 `bad interpreter: No such file or directory`，能据此定位到换行符而非脚本内容

### Requirement: 后端业务规格按表拆分
后端业务 capability SHALL 以表结构为粒度：一张业务实体表或关联表 SHALL 对应一个 `backend--<名称>/spec.md`，一个业务表规格 SHALL NOT 合并多张表。该表的字段、取值、关系、操作与约束 SHALL 由该规格承载；涉及其他表时 SHALL 引用其规格。权限矩阵作为职位—权限实体关系表配置的二维表达，SHALL 随该表规格承载，SHALL NOT 为矩阵另建表或重复维护一份规则。

表规格 SHALL 同时承载该表模块的业务职责、输入输出和跨表衔接；关联其他表 SHALL NOT 导致合并表规格，也 SHALL NOT 因为一段逻辑跨表就另开业务规格。可归属表模块的共用约束 SHALL 由该模块规格定义，其他模块通过引用复用。

#### Scenario: 实体表各自一份
- **WHEN** 撰写用户表、部门表和团队表的后端业务规格
- **THEN** 三张表各自有一个 `backend--` 规格，不合并为组织数据规格

#### Scenario: 关联表独立
- **WHEN** 撰写任务—用户（`task_user`）或标签—目标（`tag_target`）等当前业务关系的规格
- **THEN** 每张当前关系表各自有一份后端业务规格；已退役的 `user_department`、`user_team` 不作为当前关系模型示例

#### Scenario: 权限矩阵有表规格归属
- **WHEN** 撰写职位—权限实体配置及其权限矩阵
- **THEN** 由职位—权限实体关系表的同一份后端规格维护，矩阵格对应关系记录

#### Scenario: 表模块承载生成流程
- **WHEN** 撰写 AI 报告模块的触发、生成和失败规则
- **THEN** 将规则归入 AI 报告表规格，日志模块通过已规定的输入输出衔接，不单独拆成每段逻辑一份规格

### Requirement: 后端领域目录与业务规格一一对应

后端业务实现目录 SHALL 命名为 `services/XxxModule/`，业务仓储目录 SHALL 命名为 `repositories/XxxRepository/`，业务测试目录 SHALL 命名为 `tests/XxxTest/`。三种名称都指目录/Java 包，不指单个汇总类。每个这样的目录 SHALL 有且只有一份对应的 `backend--*` SPEC；同一 SPEC 的三种目录 SHALL 使用同一 Xxx 前缀，同一层 SHALL NOT 为同一 SPEC 建多个同义业务目录。一份 SPEC MAY 按实际需要只有其中部分目录或完全没有这些目录，SHALL NOT 为凑齐目录创建空包、空实现或额外门面。

#### Scenario: 一个业务目录只有一个规格归属
- **WHEN** 为任务和任务—用户关系安排实现、仓储或测试目录
- **THEN** 分别使用 Task 和 TaskUser 前缀，各自只对应 backend--task 和 backend--task-user，不合并成同时声称对应两份 SPEC 的业务目录

以下是当前业务规格的唯一命名对应，列出名称不要求创建该目录：

| 唯一对应 SPEC | services 业务实现目录 | repositories 业务仓储目录 | tests 业务测试目录 |
| --- | --- | --- | --- |
| `backend--user` | `UserModule/` | `UserRepository/` | `UserTest/` |
| `backend--department` | `DepartmentModule/` | `DepartmentRepository/` | `DepartmentTest/` |
| `backend--team` | `TeamModule/` | `TeamRepository/` | `TeamTest/` |
| `backend--user-department` | `UserDepartmentModule/` | `UserDepartmentRepository/` | `UserDepartmentTest/` |
| `backend--user-team` | `UserTeamModule/` | `UserTeamRepository/` | `UserTeamTest/` |
| `backend--role-permission` | `RolePermissionModule/` | `RolePermissionRepository/` | `RolePermissionTest/` |
| `backend--task` | `TaskModule/` | `TaskRepository/` | `TaskTest/` |
| `backend--task-user` | `TaskUserModule/` | `TaskUserRepository/` | `TaskUserTest/` |
| `backend--task-history` | `TaskHistoryModule/` | `TaskHistoryRepository/` | `TaskHistoryTest/` |
| `backend--tag` | `TagModule/` | `TagRepository/` | `TagTest/` |
| `backend--tag-target` | `TagTargetModule/` | `TagTargetRepository/` | `TagTargetTest/` |
| `backend--notification` | `NotificationModule/` | `NotificationRepository/` | `NotificationTest/` |
| `backend--comment` | `CommentModule/` | `CommentRepository/` | `CommentTest/` |
| `backend--admin-audit-log` | `AdminAuditLogModule/` | `AdminAuditLogRepository/` | `AdminAuditLogTest/` |
| `backend--journal` | `JournalModule/` | `JournalRepository/` | `JournalTest/` |
| `backend--ai-report` | `AIReportModule/` | `AIReportRepository/` | `AIReportTest/` |
| `backend--goal` | `GoalModule/` | `GoalRepository/` | `GoalTest/` |
| `backend--daily-item` | `DailyItemModule/` | `DailyItemRepository/` | `DailyItemTest/` |
| `backend--holiday-calendar` | `HolidayCalendarModule/` | `HolidayCalendarRepository/` | `HolidayCalendarTest/` |

#### Scenario: 同规格按需提供三类目录
- **WHEN** 某 backend SPEC 只有简单 Service 与测试，或没有独立仓储
- **THEN** 只建立实际需要的目录，同一规格已存在目录的 Xxx 前缀一致，不补空 Module、Repository 或门面

#### Scenario: 仓储和测试归类保持原文件
- **WHEN** 将既有仓储与测试搬入其业务目录
- **THEN** 保持原类、数据访问与测试方法输入/断言，只调整包和装配引用，不给仓储或测试提取门面，原测试仍被构建发现

`services/` 根部保留 Service 门面及必要公开事务阶段，业务实现归所属 Module；复杂度不需要拆分的 Service 可以兼作实现。仓储和测试 SHALL 直接把既有文件放进其领域目录，SHALL NOT 为目录归类提取门面、合并仓储、拆散测试链条或增加调度层；门面及跨领域调用职责引用 `standard--backend-server-foundation`。

#### Scenario: 公共内容不冒充业务目录
- **WHEN** 安排公共时间/错误类型、通用仓储基类、测试时钟或跨领域完整套件
- **THEN** 公共内容进入对应层的 shared，跨领域完整套件可进 tests/integration，不使用无唯一 backend SPEC 对应的 CommonModule、CommonRepository 或 CommonTest 目录

不能唯一归属某份 backend 业务规格的公共基础、跨领域窄事实和测试设施 SHALL 使用本层 `shared/`（可按明确职责再分子包）；完整跨领域业务套件可使用 `tests/integration/`。这些目录 SHALL NOT 使用 Module、Repository、Test 后缀冒充 backend 业务目录。`package-info.java` 保留在其描述的包内。可明确归属某业务 SPEC 的实现、仓储或测试 SHALL NOT 借 shared/integration 规避归属。

#### Scenario: 跨域整文件有明确落点
- **WHEN** 既有完整命令类或测试同时衔接多份业务 SPEC
- **THEN** 能确定主业务规格时按其唯一主归属整文件迁移，其他规格继续引用；完整跨领域套件可按明确分工进 tests/integration，不复制或拆散原有流程

跨表命令或跨规格测试有唯一主业务归属时 SHALL 整文件放在该主规格的目录，其他规格通过既有接口和 Scenario 映射衔接；SHALL NOT 因本次归类复制实现或按方法、动作继续拆文件。包迁移只调整路径、引用、必要的跨包可见性及既有装配，原 SQL、锁、事务、输入、断言和业务效果保持。

### Requirement: 前端业务规格按页面拆分
前端业务 capability SHALL 以页面为粒度：一个业务页面 SHALL 对应一个 `frontend--<名称>/spec.md`，一个页面规格 SHALL NOT 合并多个业务页面。同一页面访问多张表时 SHALL 引用相应后端规格；同一张表被多个页面使用时 SHALL NOT 以该表为单位合并这些页面规格。

#### Scenario: 不同页面分别记录
- **WHEN** 撰写人员管理页面和 AI 分析页面的规格
- **THEN** 各有一份前端页面规格

#### Scenario: 页面访问多张表
- **WHEN** 一张组织架构页面同时呈现用户、部门和团队
- **THEN** 页面仍对应一份前端规格，后端分别引用各张表规格

### Requirement: 业务规格迁移遵循分工边界
按表与按页面的拆分规则 SHALL 仅约束业务规格；部署、传输安全、接口契约、构建、代码风格、跨页面设计约定和开发流程等非业务规格 SHALL NOT 因此被强制拆分或改名。存量业务规格 SHALL 按当前迁移分工逐批处理，未纳入的表和页面 SHALL 保留。完全迁出的旧主规格 SHALL 删除；仅部分迁出的旧规格 SHALL 保留未迁出的要求。历史归档 SHALL NOT 追改。

#### Scenario: 非业务规格保留
- **WHEN** 进行业务表或页面规格迁移
- **THEN** 非业务规格不被按业务粒度重组

#### Scenario: 旧规格仍有未迁移表
- **WHEN** 从综合数据规格迁出用户表，但任务和日志表尚不在迁移分工中
- **THEN** 只移除用户相关条款，任务和日志条款保留

#### Scenario: 完全迁出的旧规格删除
- **WHEN** 某旧主规格的全部要求均已有明确迁移去向
- **THEN** 删除该旧主规格，历史归档仍保留

#### Scenario: 前端未纳入本批迁移
- **WHEN** 本批分工仅列出业务表
- **THEN** 只迁移这些表，前端页面拆分留到其对应分工

## 与其他 capability 的关系

- **`standard--repo-layout`** —— 提交规范原在该 capability 下。移到此处是因为它讲的是**书写规范**而非**仓库形状**，与「脚本的换行与执行位」同类。移动而非复制：两处必然漂移。
- **`procedure--prototype-workflow`** —— 该 capability 规定原型的提交不审不查，与本 capability 的格式要求并行不悖：不审的是**代码**，格式仍照此执行。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 业务规格迁移遵循分工边界、前端业务规格按页面拆分、后端业务规格按表拆分、后端领域目录与业务规格一一对应、提交信息禁止署名尾注、提交信息采用条目式格式、脚本以 LF 检出并带执行位、规范由入库的钩子执行 |
| 公共能力 | Feature | [71163446 提交、规格与仓库规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446) | 业务规格迁移遵循分工边界、前端业务规格按页面拆分、后端业务规格按表拆分、后端领域目录与业务规格一一对应、提交信息禁止署名尾注、提交信息采用条目式格式、脚本以 LF 检出并带执行位、规范由入库的钩子执行 |
| 公共能力 | Story | [71163447 提交条目式格式与入库钩子](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163447) | 提交信息禁止署名尾注、提交信息采用条目式格式、规范由入库的钩子执行 |
| 公共能力 | Story | [71163448 脚本 LF 检出与执行位](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163448) | 脚本以 LF 检出并带执行位 |
| 公共能力 | Story | [71163449 业务规格按表按页面拆分](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163449) | 业务规格迁移遵循分工边界、前端业务规格按页面拆分、后端业务规格按表拆分 |
| 公共能力 | Story | [71305950 领域目录与规格对应](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305950) | 后端领域目录与业务规格一一对应 |
