# 客户目录排序迁移发布说明（V68）

适用范围：`add-app-customer-alphabet-index`。V68 是一次性前向迁移，排序键回填全部在 Flyway 内完成；
运行时禁止双读双写，不允许在迁移期间开放旧版本或新版本业务入口。

## 1. 停流与前置条件

1. 停止所有写入并关闭业务入口（服务先停流量，再停止实例），确认无在途写事务。
2. 预检实例存储：InnoDB 行格式必须为 `DYNAMIC`、页大小至少 8 KiB。
   `V68` 会在迁移开头再次检查，不满足时显式失败并保持应用关闭；不得改用前缀索引或截断名称。
3. 确认待迁移库中所有客户名称均为非空且不超过 128 码点；异常名称需在封闭期内修正后再迁移。

## 2. 执行迁移与核验

1. 仅执行 Flyway 迁移到目标版本（含 V68）。迁移依次经历
   `PREPARED → COLUMNS → BACKFILL → VALIDATE → CONSTRAINTS → FINALIZED`，
   中途失败不会写入目标版本成功记录。
2. 核验成功记录唯一：
   - `flyway_schema_history` 中 `version='68'` 仅一条 `success=1`，无待执行版本；
   - `customer_directory_migration_state.phase = 'FINALIZED'`。
3. 核验目标结构与数据：
   - `customer` 新增 `directory_group TINYINT UNSIGNED NOT NULL`、`directory_key VARBINARY(768) NOT NULL`、
     `directory_name_bytes VARBINARY(512) GENERATED ALWAYS AS (CAST(name AS BINARY)) STORED`；
   - 三个 CHECK 约束存在，`idx_customer_directory (directory_group, directory_key, directory_name_bytes, id)`
     列序正确、无前缀索引；
   - 空键、超长键、越界分组、派生列与名称不一致的行数均为 0；
   - 业务字段（含 `updated_at`）与授权关系与迁移前一致。
4. 启动新版本服务。只读启动检查 `CustomerDirectoryReadiness` 会再次核验列、约束、索引列序与数据，
   任一异常立即抛出并阻止开放；不得绕过检查降级运行。
5. 核对目录接口的授权范围与分组总数通过后，再恢复流量并按新结构发布 APP。

## 3. 失败与中断后的前向恢复

1. 保持应用关闭，不删除 `customer_directory_migration_state`，不回滚或修改已成功的 Flyway 记录，
   不手工重建目标表，不做运行时双写。
2. 根据 Flyway 报错定位失败阶段与问题行（名称校验位于业务基线记录之前，修正后可重新记录基线）：
   - `PREPARED` 名称校验失败：修正非法名称（保持业务含义与时间戳）；
   - `BACKFILL`/`VALIDATE` 校验失败：按纯函数 `CustomerDirectoryKeys.of(name)` 修正错误键或补齐缺失行，
     只更新目录列，显式保持原 `updated_at`（例如 `updated_at=updated_at`）；
   - `CONSTRAINTS`/`FINALIZED` 缺失约束或索引：按迁移定义补齐缺失的最终约束/索引。
3. 已完成阶段的状态与数据保持不变，迁移会从当前 `phase` 继续向前执行；已回填行不再改写，
   缺失项补齐后重新执行全量重算校验。
4. Flyway 因失败记录无法再次执行时，仅执行 `repair` 清理失败记录（不得清除成功版本），
   再重新迁移到目标版本，确认成功记录唯一且 `phase='FINALIZED'`。
5. 目标版本成功后重新执行只读启动检查；检查通过前应用保持关闭。确认目录总数与授权范围后再开放流量。
