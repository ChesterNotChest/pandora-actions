# Tasks

## 1. 合同表及权限

- [x] 1.1 新增 EmployeeContract 实体、领域Repository和前向迁移，包含非空唯一对象Key、DATE、disabled_at与索引，不加派生列；验证 backend--employee-contract / 合同事实日期与永久停用 / 固定与无固定期限入库、非法字段整单拒绝。
- [x] 1.2 扩展ectr矩阵仅管理员mng，其余stp，合并cust/memb增量而不覆盖；验证 backend--role-permission / 劳动合同权限矩阵增量 / 劳动合同五职位矩阵，并运行既有资源解析回归。

## 2. 状态与区间事务

- [x] 2.1 实现 EmployeeContractStatus 公共纯函数与 BusinessDate注入，覆盖 backend--employee-contract / 统一纯函数派生状态 / 日期边界与开放结束、签订日期和时区不歧义，运行 EmployeeContractStatusTest。
- [x] 2.2 实现 Operations/Service 的创建与只读列表详情，用用户行锁保护闭区间判定，提供全局defaultContractId；验证 backend--employee-contract / 同员工未停用期间互斥 / 相交相邻与不同员工、停用释放与无期限，以及 全局默认合同与分页一致 / 默认合同不在历史第一页。
- [x] 2.3 实现不可逆幂等停用及首次disabled_at保持，接真实审计事务；验证 backend--employee-contract / 合同事实日期与永久停用 / 停用末态与历史保留，并注入审计失败验证回滚。
- [ ] 2.4 用真实两连接覆盖 backend--employee-contract / 同员工未停用期间互斥 / 并发新增和停用；验证最多一个相交新增成功、先停用后新增按锁后事实处理及无死锁锁序。

## 3. OSS附件与提交凭据

- [x] 3.1 在共享OSS计划已实施后实现 EmployeeContractAttachments 的真实PDF20MiB准入、UUIDKey及固定载荷HMAC receipt，配置签名Key/时效且不建File表；验证 backend--employee-contract / 管理员专属受控附件 / 上传准入与提交前提，运行 EmployeeContractHttpTest/OssTest。
- [x] 3.2 实现上传成功后完整创建、Key唯一及同receipt同内容幂等重试，拒绝伪造/过期/换用户/换操作者；用真实事务和对象替身验证不接受任意Key、缺对象/摘要不一致不入库。
- [x] 3.3 实现受控附件下载，列表DTO不泄露Key/凭据，核验管理员及路径员工/合同一致；验证 backend--employee-contract / 管理员专属受控附件 / 角色与附件隔离，含已离职人员历史合同。
- [x] 3.4 实现有界孤儿扫描及用户锁后引用复核，确认回滚/未知提交/读库失败/进程退出/清理失败路径；验证 backend--employee-contract / 管理员专属受控附件 / 失败与未知提交不误删，不删除已提交或已停用附件，运行OSS集成测试。
- [ ] 3.5 在 EmployeeContractHttpTest/OssTest 落实凭据身份/时效、已提交响应丢失后重试及有界清理分支；验证 backend--employee-contract / 上传幂等重试与有界孤儿清理 / 响应丢失后的同凭据重试、凭据时效和身份绑定、清理宽限与引用保护，观察记录数和对象删除集合。
- [x] 3.6 在附件读DTO与下载头共用合同编号安全化命名；验证 backend--employee-contract / 历史附件命名不依赖上传临时名称 / 历史下载命名与内容，断言UTF-8下载头、控制字符/分隔符处置及实际历史PDF字节，不增原文件名列。
- [ ] 3.7 在现有部署入口复用同一密钥初始化逻辑：首次生成32字节强随机密钥并保存至既有持久环境配置，再向同环境所有实例注入；已有合法值不覆盖，并发初始化原子复用，配置非法或不可保存时明确失败，密钥不进入日志/源码/构建产物。验证 backend--employee-contract / 上传凭据密钥首次生成并持久复用 / 首次初始化与并发复用、重启及多实例验证原凭据，执行真实初始化逻辑及重启/跨实例验签测试，不以读取脚本文字代替行为验证。

## 4. 到期提醒及契约整合

- [x] 4.1 实现统一状态派生的批量expiry-reminders query，不逐人请求或落库天数；验证 backend--employee-contract / 到期提醒按页面人员批量读取 / 提醒边界和批量范围，断言0/1/30/31及无期限/停用/未生效。
- [ ] 4.2 导出完整契约及生成客户端，补HMAC配置与部署样例，不写密钥或本地回退；运行契约/后端检查，B据此接线。
- [ ] 4.3 与合同B联调上传、创建、冲突、历史下载、停用及提醒；逐项确认test-plan实际断言并执行相关MySQL/OSS/HTTP回归，保持尚未完成项未勾选。

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 界面分工提交实际截图供用户审核，审核通过后提交；按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射需要变化时，先更新所属计划并重新独立审查，不弱化测试匹配实现。
