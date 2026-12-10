# Design

## Context

当前 `dev` 为 0ea19315（规划时）。客户已有授权、对接和任务引用；`membership` 与 `customer_membership` 两表仍存在，`memb` 权限仍登记。旧 `add-customer-excel-import` 计划把会员模型退役和 Excel 导入合并；本变更只承接会员模型简化部分，`sourceOrderAt`、导入预览/提交和 `CUSTOMER_IMPORT` 审计留给后续 `import-customers-from-excel`。

## Goals / Non-Goals

**Goals:**

- 删除 `membership` 与 `customer_membership`，把会员到期日、权益返利和两个统计并入客户。
- 同步撤下 `memb` 权限、会员目录/关系 API、DTO、实体、仓储、服务、页面和客户端适配。
- 保留客户投影、六项授权 bool、人工/自动收回、对接时间轴和 PR124 收回 picker/物理删除行为。
- 删除会员关系审计写入口，历史审计只读。

**Non-Goals:**

- 不实现 Excel 导入、六必需列、名称判新、preview/commit、导入页面或 `CUSTOMER_IMPORT` 审计。
- 不新增 `sourceOrderAt`/`source_order_at`；该字段由 B 的 V66 引入。
- 不迁移旧会员定义/关系数据、不备份、不做运行时兼容或回退。
- 不新增客户名称唯一约束、序号/ID 绑定、订单/导入任务/批次表或额外 SPEC 检查器。

## Decisions

### D1 V65 数据模型与一次性退役

V65（当前规划号，实施再核）：

- `customer` 新增 `membership_expires_on DATE NULL`、`benefits_returned_amount DECIMAL(18,2) NULL`、`activity_participation_count INT NOT NULL DEFAULT 0`、`no_win_count INT NOT NULL DEFAULT 0`。
- `customer_user` 增加 `can_view_activity_participation_count BOOLEAN NOT NULL DEFAULT FALSE` 和 `can_view_no_win_count BOOLEAN NOT NULL DEFAULT FALSE`；分别对应 API 的 `canViewActivityParticipationCount`、`canViewNoWinCount`。已有授权默认不获得这两项查看权，不重建或删除已有关系。
- V65 不新增 `source_order_at`；B 的 V66 只补该列。
- 直接删除 `customer_membership`、`membership` 两表；旧数据可弃，不迁入客户、不备份、不保留旧 API 或兼容读取。
- 删除 `role_permission` 中 `memb` 行；`cust` 矩阵保持。
- 客户名称不加唯一约束；本变更不做名称匹配或导入。
- `.openspec.yaml` 声明 `retire_capabilities: true`，由官方 sync/archive 退役两个会员规格。

### D2 客户字段、投影与授权

- 四个客户字段正常通过 `cust` 权限创建/编辑；金额以非负 JSON 十进制字符串处理，最多 16 位整数和 2 位小数，日期为 DATE，两个次数非负且默认 0。
- 客户列表、搜索和详情投影：只有 id、name、customerType 是基本字段；活动参与次数、未中奖次数分别按新增两项 bool 裁剪，未授权时键不存在，不能以 0 或空占位；contact/address/notes 仍按原三项 bool；`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅当 `can_view_membership=true` 时出现；删除 `membershipBenefits`。
- 六项授权为联系方式、地址、备注、会员权益、活动参与次数、未中奖次数；后两项各自独立，会员到期日与已返金额仍共用原 `can_view_membership`。全部默认 false，仅创始人维护；人员姓名、收回时刻、人工/到期物理删除及重复创建规则保持。
- 沿用现有客户授权弹窗与开关布局，只追加两个统计开关；不迁到逐字段“+人员”模式，不增加共享标签条，不改共享人员选择器或面包屑。
- 会员身份仅由 `membershipExpiresOn` 与当前业务日期比较派生：空日期或早于业务当天为非会员，当天及之后为会员；不新增数据库字段、接口字段或可编辑开关来独立保存会员身份。
- 业务日复用现有 `BusinessTime`（`PANDORA_TIME_ZONE`，默认 +08:00）：由 `BusinessTime.today(clock)` 取得日期；客户端模型提供 `isMemberOn(业务日期)` 纯派生方法，测试固定 clock 后传入业务日验证 null/昨日/今日/明日。当前页面继续仅展示到期日与返利，不新增“会员身份”行或开关；未来读取会员身份也使用同一派生方法。
- 任务内客户投影同步六项授权：扩展既有 `CustomerUserGrantSnapshot`、构造它的仓储查询和 `CustomerOperations.project`，与客户详情相同字段组及键裁剪，保留 task view + 有效 customer_task/customer_user 前提；不允许创始人目录 mng 绕过任务内关系。
- 六项授权 bool 只控制字段组可见性，与会员身份独立；会员到期不改变授权，不触发客户或授权失效、删除、屏蔽或通知。已有到期日和返利仍按授权展示。
- 创始人始终全量读写；普通人及管理员只读本人有效关联，并逐组按六项 bool 投影。没有某项字段查看权不影响客户关系本身和其它已授字段。
- 客户列表的资料维护入口为现有客户行进入详情后的原位编辑，不在列表新增独立编辑按钮。
- 客户手工维护沿用原边界校验，不增加额外写入门槛。

### D3 退役面与历史保留

- 删除 membership/customer_membership 的 API、DTO、实体、仓储、服务、控制器端点、页面、客户端适配和 `memb` 权限。
- 删除 `CUSTOMER_MEMBERSHIP_ADD/REMOVE` 的新写入口与审计构造；历史 action、标签和详情只读保留，不回写或删除。
- 保持 PR124 的收回 picker/最早分钟向上取整、客户授权人工/到期物理删除、客户详情对接记录时间轴不变。
- 不修改历史归档、已执行迁移或主规格；本轮只写两个新 change。

### D4 旧计划归属与衔接

- `backend--customer` 旧新增 requirement 的“正常维护会员日期、返利与统计”场景归 A；`sourceOrderAt 只读`场景归 B 的独立只读元数据 requirement。
- `backend--customer` 客户范围/字段裁剪、`backend--customer-user` 共用授权谓词、`backend--role-permission`、`standard--backend-data-model-common` 和两个会员能力的 REMOVED 归 A。
- `backend--admin-audit-log` 的会员关系审计 REMOVED 归 A；导入系统日志 MODIFIED 和 `CUSTOMER_IMPORT` ADDED 归 B。
- `frontend--field-customer-list`：A 的 MODIFIED 去掉会员目录、保留新建和资料手工维护；B 在同一 requirement 的 A 最终文本上增加导入。`frontend--field-customer-detail` 的退役、字段可见性和六项授权归 A。
- `backend--customer-import`、`frontend--admin-operation-audit`、`standard--frontend-visual-style` 的导入相关内容归 B。B 的所有 MODIFIED 必须基于 A 同步后的最终内容，不从当前 main 机械覆盖 A。
- 归档同步主规格时，`frontend--field-customer-list` 的 Purpose 分两步。A 第一步改为：`APP 客户列表从我的页进入，承载服务端授权后的客户摘要与创始人的新建、资料维护入口，保持既有五个底部栏目以及分页和失败反馈方式。` B 第二步再增加 Excel 导入。两份 change 均不在本阶段修改主规格。

## Risks / Trade-offs

- **退役数据不可恢复**：两张会员表直接删除且无备份；历史审计仍可读，但不迁入客户。
- **同名客户**：本变更不新增唯一约束，也不实现导入匹配；同名歧义留给 B 的导入逐行 CONFLICT。
- **历史审计**：动作码/标签保留只读，但旧会员写端点已不存在，不能从历史记录重新触发写。
- **PR124 回归**：退役会员目录时必须保留收回 picker、物理删除和对接时间轴，避免把无关客户能力一起删除。
