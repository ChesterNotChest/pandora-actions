# 实现审查

## 审查记录

- PR：#108，`feat/contract-a-backend`。
- 实现提交：`455fba19adf2aeff534f36901d0871bf9fd87b0b`。
- 依据：分配的 `add-employee-contract-a-backend` 全部两份增量 SPEC、proposal、design、tasks、test-plan，实际后端、迁移、配置和测试正文。
- 本轮仅更新本审查记录；未修改实现、规格、任务勾选或测试，也未运行测试。

## 结论

VERDICT: REQUEST_CHANGES

本分支正确使用了分配的 SPEC，没有另起炉灶，也未修改批准的规格内容。HMAC 上传凭据、PDFBox 解析、受控下载、孤儿对象清理及合同审计均有 design D2–D5 的明确依据，属于本分工。以下问题须按该规格修正，不另拟替代合同。

## 审查意见

### 1. [P1] 同凭据重试先被自身合同的重叠检查拒绝

定位：[EmployeeContractOperations.create](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractOperations.java#L98)。

创建已提交、响应丢失后，用同 receipt、同字段重试，现有未停用合同会在重叠循环中命中自身，立即返回 409；后面的同对象幂等返回永远到不了。依照 `backend--employee-contract / 上传幂等重试与有界孤儿清理 / 响应丢失后的同凭据重试` 和 design D4，在同一用户锁内先识别同对象已提交事实：同字段返回原主键，改字段 409；只有真正的新合同再检查期间互斥。补足该场景的记录数与对象保持断言。

### 2. [P1] 传输层仍把合法 PDF 限制在 3 MiB

定位：[application.yml multipart](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/resources/application.yml#L61)。

Service 虽允许 20 MiB，现行 `max-file-size: 3MB`、`max-request-size: 4MB` 会让较大合法 PDF 在进入 Service 前被拒绝。依照 `管理员专属受控附件 / 上传准入与提交前提` 和 design D4，使 multipart 容量容纳 20 MiB 文件及封装开销，头像原有 2 MiB 业务限制继续由头像入口保持。通过真实 HTTP 上传验证上限文件与超一字节的行为。

### 3. [P2] 把在职状态额外变成了合同访问和创建门槛

定位：[create 的在职检查](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractOperations.java#L93)、[requireUser](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractOperations.java#L175)。

管理员为离职人员上传、新增、读取历史列表/详情或停用合同，都会因 `!user.isActive()` 返回不存在。design D2 明确“创建不要求员工在职”“离职保留合同历史，不自动停用”，D4 只要求目标员工真实存在。移除这项额外门槛，保持操作者的 ectr 管理员授权和合同归属检查；覆盖离职员工已有合同读取和合法维护。

### 4. [P2] 孤儿清理总是重扫第一页，后续对象永久到不了

定位：[cleanupOnce 的 list 调用](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L59)。

每次都用空延续游标读取前 `limit` 条，且不消费返回游标。只要第一页全是永久保留的已引用附件，后续页的无引用对象在任意多次调用后仍不会被检查。按 design D4 的有界分页继续扫描；每次工作量有界，同时保证后续页能推进，不新增持久游标表。

### 5. [P2] 清理未确认用户存在及完整 Key 形状就执行删除

定位：[清理前置检查与删除](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L63)、[userIdOf](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L85)。

Key 只解析前面的正整数，未校验余下对象名；`UserLifecycleLockPort` 对不存在用户的无操作锁并不抛异常，清理也没有再确认用户存在。因此类似本环境前缀下“数字/未知路径”的对象、或用户已不存在的对象，会被当成合法孤儿删除。依照 design D4 明确的“无用户、Key 不规范跳过”，先确认合同 Key 的完整形状，并在锁后确认真实用户，随后才查引用并删除。保护已停用合同引用的现有判断应保留。

### 6. [P2] 附件复核和清理事务没有遵守批准的用户锁边界

定位：[创建先验对象再取锁](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractOperations.java#L91)、[整页清理事务](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L55)。

创建在取得用户锁之前读对象验证，锁内没有再核对对象；清理则由一个 REQUIRES_NEW 事务覆盖整页，逐步持有多名用户的锁直到整页结束。design D2/D4 要求创建在用户锁内复核附件；清理按解析出的用户取得独立事务，锁内复核全部引用后删除。请按该顺序收敛事务阶段，使创建与清理使用同一个用户锁协议，并及时释放每名用户的锁。

### 7. [P2] 可配置凭据时效与固定清理宽限之间没有约束

定位：[固定 GRACE](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L29)、[可配置 receipt TTL](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/resources/application.yml#L133)。

receipt TTL 可以配置，但清理固定 24 小时，没有验证“24 小时严格大于 TTL 加 OSS 总预算”。配置 TTL 超过 24 小时后，仍有效且允许提交的上传对象就会被清理。按 design D4 验证这两个时限的关系；配置不满足关系时明确拒绝，而不是接受会误删有效上传的组合。

### 8. [P2] 已勾选能力的验收缺失，现有跨页默认测试夹具本身无法成立

定位：[defaultContractIsGlobal](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java#L178)、[tasks.md](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/openspec/changes/add-employee-contract-a-backend/tasks.md#L1)。

该测试先创建第二份重叠无固定期限合同，才停用前一份，第二次循环就会冲突；即使调整顺序，最终最新合同也落在第一页，仍不构成“默认合同在后页”的输入。请按 `全局默认合同与分页一致 / 默认合同不在历史第一页` 构造真实跨页输入并验证正确 id。

任务 2.4、3.5、4.2、4.3 仍未完成；3.1、3.2、3.3、3.4 等已勾选项引用的 HTTP/OSS 测试尚未交付，五职位授权及审计失败回滚等对应断言也未落实。按现有 test-plan 补齐业务断言，完成既定并发、HTTP/OSS 验证及 OpenAPI/生成客户端导出；未完成项恢复未勾选，不新增针对规格文字的检查器，也不弱化断言匹配当前实现。

## QUESTIONS 清退

本 change 的 Q1–Q5 均已有设计依据或属于实施待办：签名配置对应 D4/D5，清理对应 D4，PDFBox 选型已按 D4 落实，契约导出及测试环境对应任务 4.2、2.4、3.5、4.3。按现有设计完成工作并核对后删除已解决问题，不把例行接线、配置和验证继续作为待用户决策的问题保留。
