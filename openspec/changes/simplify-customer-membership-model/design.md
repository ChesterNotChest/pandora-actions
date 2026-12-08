# Design

## Context

当前 `dev` 为 0ea19315（规划时）。客户已有授权、对接和任务引用；`membership` 与 `customer_membership` 两表仍存在，`memb` 权限仍登记。旧 `add-customer-excel-import` 计划把会员模型退役和 Excel 导入合并；本变更只承接会员模型简化部分，`sourceOrderAt`、导入预览/提交和 `CUSTOMER_IMPORT` 审计留给后续 `import-customers-from-excel`。

## Goals / Non-Goals

**Goals:**

- 删除 `membership` 与 `customer_membership`，把会员到期日、权益返利和两个统计并入客户。
- 同步撤下 `memb` 权限、会员目录/关系 API、DTO、实体、仓储、服务、页面和客户端适配。
- 保留客户投影、四项授权 bool、人工/自动收回、对接时间轴和 PR124 收回 picker/物理删除行为。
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
- V65 不新增 `source_order_at`；B 的 V66 只补该列。
- 直接删除 `customer_membership`、`membership` 两表；旧数据可弃，不迁入客户、不备份、不保留旧 API 或兼容读取。
- 删除 `role_permission` 中 `memb` 行；`cust` 矩阵保持。
- 客户名称不加唯一约束；本变更不做名称匹配或导入。
- `.openspec.yaml` 声明 `retire_capabilities: true`，由官方 sync/archive 退役两个会员规格。

### D2 客户字段、投影与授权

- 四个客户字段正常通过 `cust` 权限创建/编辑；金额以十进制字符串处理，日期为 DATE，两个次数非负且默认 0。
- 客户详情投影：统计为基础字段；contact/address/notes 仍按原三项 bool；`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅当 `can_view_membership=true` 时出现；删除 `membershipBenefits`。
- 四项授权 bool 仍为联系方式、地址、备注、会员权益；新增默认 false，授权名单真实姓名和“未知人员”规则不变。
- 到期日过期只记录/展示，不自动失效、删除、屏蔽或通知。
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
- `frontend--field-customer-list`：A 的 MODIFIED 去掉会员目录、保留新建和资料手工维护；B 在同一 requirement 的 A 最终文本上增加导入。`frontend--field-customer-detail` 的退役、字段可见性和四项授权归 A。
- `backend--customer-import`、`frontend--admin-operation-audit`、`standard--frontend-visual-style` 的导入相关内容归 B。B 的所有 MODIFIED 必须基于 A 同步后的最终内容，不从当前 main 机械覆盖 A。
- 归档同步主规格时，`frontend--field-customer-list` 的 Purpose 分两步。A 第一步改为：`APP 客户列表从我的页进入，承载服务端授权后的客户摘要与创始人的新建、资料维护入口，保持既有五个底部栏目以及分页和失败反馈方式。` B 第二步再增加 Excel 导入。两份 change 均不在本阶段修改主规格。

## Risks / Trade-offs

- **退役数据不可恢复**：两张会员表直接删除且无备份；历史审计仍可读，但不迁入客户。
- **同名客户**：本变更不新增唯一约束，也不实现导入匹配；同名歧义留给 B 的导入逐行 CONFLICT。
- **历史审计**：动作码/标签保留只读，但旧会员写端点已不存在，不能从历史记录重新触发写。
- **PR124 回归**：退役会员目录时必须保留收回 picker、物理删除和对接时间轴，避免把无关客户能力一起删除。
