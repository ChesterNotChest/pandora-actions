# Design

## Context

当前无 employee_contract。已有用户生命周期行锁、业务日期 `services/shared/BusinessDate`、操作审计与管理员人员管理权限可复用。共享 OSS 的唯一前置是 `plan/oss-object-storage` 的 `add-oss-object-storage` 计划实施完成；该计划尚未实施时不得用 AvatarStorage 或本地磁盘临时替代。

实施分支建议 `feat/employee-contract-backend`；B 为 `feat/employee-contract-web`。A 负责接口、生成物及真实事务/OSS 验证；B 在人员双栏改版之上接右栏。这里的劳动合同不是 customer_membership，字段与授权不得混用。

## Goals / Non-Goals

**Goals:** 管理员专属、事实与派生分开、真实 PDF 和两阶段上传、不可重叠与停用末态、安全附件读取/清理及批量到期提示。

**Non-Goals:** APP 劳动合同、创始人全局合同权限、修改已提交合同事实、恢复停用合同、电子签约、转存历史本地附件、File表、公开 OSS URL。

## Decisions

### D1. 唯一表及代码落点

employee_contract：contract_id BIGINT 主键；user_id BIGINT NOT NULL FK app_user；attachment_object_key VARCHAR(255) NOT NULL UNIQUE；contract_no VARCHAR(64) NOT NULL；term_type VARCHAR(16) NOT NULL；signed_on/starts_on DATE NOT NULL；ends_on DATE 可空；disabled_at DATETIME(3) 可空；created_at/updated_at DATETIME(3) NOT NULL。索引 `(user_id,disabled_at,starts_on,ends_on,contract_id)`。FIXED 必须结束≥开始，INDEFINITE 必须结束为空；不额外强制签订日期早于开始，生效完全按开始日期。合同编号不是用户或文件的主键，不假设跨员工全局唯一。

```text
schema/EmployeeContract.java
repositories/EmployeeContractRepository/EmployeeContractRepository.java
services/EmployeeContractService.java
services/EmployeeContractCleanupService.java
services/EmployeeContractModule/EmployeeContractOperations.java
services/EmployeeContractModule/EmployeeContractAttachments.java
services/EmployeeContractModule/EmployeeContractStatus.java
requests/EmployeeContractDtos.java
controller/EmployeeContractController.java
tests/EmployeeContractTest/{EmployeeContractMysqlTest,EmployeeContractHttpTest,
                          EmployeeContractStatusTest,EmployeeContractOssTest}.java
```

Operations 承载记录/重叠/提醒；Attachments 作为本领域完整文件处理类负责 PDF、Key、上传凭据及清理，不按每一步拆类；Status 提供公共纯函数。Service 根目录只保留事务入口与必要清理事务阶段，不增加无对应业务 SPEC 的 OssModule 或 FileRepository。

### D2. 公共派生方法和区间

`EmployeeContractStatus.of(disabledAt,startsOn,endsOn,today)` 顺序固定：停用→开始前未生效→有结束且今天大于结束为到期→生效中。`daysUntilExpiry(...)` 只对未停用、生效中、结束非空且日差在0–30返回整数，其余为空。today 只取 BusinessDate.today，注入时钟以测试业务午夜；不使用数据库 CURDATE 或浏览器时区，不存 status、active、daysRemaining。

在既有 `UserLifecycleLockPort`/用户锁入口持目标 user 行锁，锁后确认真实用户，查询同一 user 所有 disabled_at 为空的合同。区间相交条件：`newEnd IS NULL OR oldStart<=newEnd` 且 `oldEnd IS NULL OR newStart<=oldEnd`。闭区间端点相等冲突，次日开始合法，已停用全部排除。用户 id 不同互不阻挡。停用同样先用户行再合同行锁；不持合同锁后反向取用户锁。创建不要求员工在职，不修改人事状态；离职保留合同历史，不自动停用，合同状态只依合同事实。

### D3. 固定 API 与授权

新增 ectr：仅 ADMIN view/edit=mng，其他职位含 FOUNDER 均 stp；不引用 user:view 的 mng 推出合同资格。HTTP 调用端即使是 APP 也由同一后台资格核验拒绝非管理员，不能以客户端来源头作安全边界。

| API | 请求 / 返回 |
|---|---|
| GET /api/users/{userId}/employee-contracts | page/size默认20上限100；startsOn DESC,contractId DESC；返回 EmployeeContractPage{items,page,size,total,defaultContractId,asOfDate}；item含事实、派生status、派生attachmentName及受控下载路径，不含凭据或原始对象Key |
| GET /api/users/{userId}/employee-contracts/{contractId} | 核验合同归属该员工；返回选定记录及相同派生状态 |
| POST /api/users/{userId}/employee-contract-uploads | multipart file，仅真实 PDF≤20971520字节；成功返回 uploadReceipt、显示文件名、size、expiresAt，不提前创建合同 |
| POST /api/users/{userId}/employee-contracts | contractNo,termType,signedOn,startsOn,endsOn,uploadReceipt；完整合法后创建，返回合同；日期 ISO yyyy-MM-dd |
| POST /api/users/{userId}/employee-contracts/{contractId}/disable | 空体；幂等记录首次 disabled_at，返回已停用事实 |
| GET /api/users/{userId}/employee-contracts/{contractId}/attachment | 认证、ectr:view、员工归属核验后流式 attachment 下载，文件名为合同编号安全化后加.pdf（去控制字符，路径分隔符换下划线，UTF-8 Content-Disposition编码），application/pdf，private,no-store |
| POST /api/employee-contracts/expiry-reminders/query | `{userIds:[本页至多100个正整数]}`；重复id去重，一次批量查询，返回 `{asOfDate,items:[{userId,contractId,daysRemaining}]}`；不新增用户DTO合同字段 |

提醒是只读请求，沿用现有读取模式可采用 POST query；不为请求形状发业务写审计。下载只从数据库中该员工该合同的 Key 取对象，不允许 URL/Key 直传；响应不得泄露 SDK 签名、Bucket 地址或元数据凭据。创建 400 字段错误、403 无资格、404 已授权不存在、409 区间冲突；并发异常映射稳定错误，不由前端猜测。

列表全局 defaultContractId 不受当前页限制：未停用且生效中的合同优先；无此合同时取未停用的最早 startsOn、再最小id 的未生效合同；否则取 startsOn DESC,id DESC 第一条历史，全部为空才为 null。B用此id取详情，不从第一页猜测。

### D4. 上传凭据与失败处理

上传入口在 Service 检查当前管理员资格和目标员工真实存在，读取字节数以实际流量为准；解析必须为可打开 PDF，不以扩展名/MIME 判断。使用 Apache PDFBox 的稳定3系库并在实施 pom 锁定版本；缺头、损坏、加密而不可解析的文件拒绝。最大20MiB是既定业务限制，传输层 multipart 配置至少能容纳该文件及封装开销；不得影响头像原2MiB业务限制。

复用 OssStorage.put/get/delete/list，Key 为 `{OSS_KEY_PREFIX}/employee-contracts/{userId}/{uuid}.pdf`，不使用 AvatarStorage。上传确认后生成 HMAC-SHA256 凭据，载荷固定版本、actorId、userId、objectKey、实际size、SHA256、issuedAt、expiresAt；Base64URL payload+签名，常量时间比较。仅本领域类实现这一小型 receipt，不引入全局文件登记表。凭据有效期默认1小时且可配置。伪造、过期、换用户或换操作者都拒绝。

`EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY` 采用用户确认的“首次自动生成后保存复用”：部署初始化在分发配置、启动应用实例之前检查现有环境配置；字段缺失或为空时，使用密码学安全随机源生成32字节随机数，以Base64文本保存到该环境既有的持久配置，再通过环境变量注入。dev沿用 `/opt/pandora/dev.env`，现有另一部署入口沿用 `$DEPLOY_DIR/ai.env`；初始化逻辑由两入口复用，不另建密钥服务、业务表或OSS密钥对象。非空且合法的既有值原样复用，不要求操作者手工生成。

首次写入须互斥且原子，只保留一份最终生效密钥；不改动同文件的其它配置，保存文件仅允许部署身份读写，不向源码、构建产物或日志输出密钥。已有非空配置非法或无法读取/保存时明确失败，不覆盖原值。配置独立于容器、镜像及临时工作区保存，重启和重新部署均不覆盖；同一环境的所有实例由同一配置源取得同一值，不在应用实例内部各自生成。凭据有效期内，由任一实例签发的凭据在重启后及其它实例上仍可验证，沿用原有身份、摘要和时效检查。

创建事务持用户锁，验凭据与区间后对该 Key 的 get 验证存在、长度及摘要，数据库唯一 Key 保证一次上传最多对应一份合同。相同凭据重试且全部字段相同返回已有记录；不同字段复用同 Key 返回409，不覆盖事实。Key来自签名凭据，不接受客户端任意对象引用。

上传失败或超时不发成功 receipt；确认无引用的本次对象可尽力补偿，未知结果留给清理。上传响应的原显示文件名仅供未提交表单展示；提交后的attachmentName和下载文件名一律由contractNo安全化加.pdf派生，不新增原文件名列，历史刷新也保持同一命名。

创建字段/区间失败保留 receipt 直到其到期以便改表单；事务明确回滚也不立即删除仍可重试的有效上传。提交响应丢失时用同 receipt 重试查询已提交事实，不再次上传；未知数据库结果不删除对象。已提交或已停用合同的对象永久保留，不存在替换/删除接口。

CleanupService 只扫描本环境 employee-contracts 前缀，分页有界、宽限期24小时且严格大于receipt有效期加OSS总预算。解析出user后按同一用户行锁取得新事务，锁后查所有合同引用；确认未引用才删。无用户、数据库不可查、Key不规范或锁失败跳过，后续再查；不删有引用历史。双实例并发依同一行锁，扫描游标仅内存性能优化。公共 OSS 本身不感知合同业务。

### D5. 集成与迁移

后端新 Flyway 只创建合同表和 ectr 矩阵；实施时确定最新版本号，不预占或改旧迁移，不回填旧用户/任务。共享资源登记和客户 A 的相同通用 MODIFIED 块合入时保留两边新增 cust/memb/ectr，不重写已有资源配置。

成功新增/停用使用既有审计同事务，动作 EMPLOYEE_CONTRACT_CREATE/DISABLE；上传也按已认证业务写入口记录 EMPLOYEE_CONTRACT_UPLOAD，成功审计失败则不交付凭据，遗留对象按上条回收。审计只记录员工/合同id、期限与安全结果，不含附件正文、receipt、签名Key、身份证/电话；读取和提醒不记写审计。

UserList 不增加合同持久列，提醒用单次批量端点由 B 在人员页加载完成后调用；独立失败不阻塞人员基础列表，显示可重试状态，不能把失败当作“无提醒”。不改APP通用人员摘要生成字段。A 导出 OpenAPI 和生成 Dart 客户端，B只消费。

## Risks / Trade-offs

- 选两阶段上传是为满足“成功得到OSS信息才可提交”，需要签名 receipt 和无引用对象回收；只存任意Key会失去上传者/员工绑定。
- MySQL 无跨行日期排斥约束，必须真实用户锁串行，不能只依赖单测或数据库唯一键模拟区间互斥。
- PDF解析与20MiB输入有实际资源开销；验证真实容器和并发，不为跑绿削减验证能力或退回只检查文件后缀。
