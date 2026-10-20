# Spec Delta

## ADDED Requirements

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出
所有表示绝对时刻的请求字段 SHALL 接受带显式 UTC offset 的 ISO 8601 值（`Z` 或 `±HH:MM`）；缺少 offset 或小数秒超过 3 位 SHALL 返回 `VALIDATION_FAILED`，SHALL NOT 静默按服务端时区解释或截断。所有时刻响应 SHALL 输出 UTC `Z` 且固定 3 位小数毫秒。`YYYY-MM-DD` 日期字段 SHALL 保持日期语义，不转成时刻。

#### Scenario: 带偏移输入归一为 UTC
- **WHEN** 请求提交 `2026-10-01T08:00:00.123+08:00`
- **THEN** 服务端按同一瞬时接受，并在响应中输出 `2026-10-01T00:00:00.123Z`

#### Scenario: 缺少偏移被拒绝
- **WHEN** 请求提交不带 `Z` 或 `±HH:MM` 的时刻
- **THEN** 返回 `VALIDATION_FAILED` 并定位该字段，不按 JVM 或数据库会话时区猜测

#### Scenario: 响应统一为 UTC 毫秒
- **WHEN** 检查任一绝对时刻响应字段
- **THEN** 值以 `Z` 结尾且小数秒固定 3 位，不使用本地无偏移时间

#### Scenario: 日期字段不转时刻
- **WHEN** 请求或响应包含 `YYYY-MM-DD` 业务日期
- **THEN** 字段保持日期字符串，不附加时间或偏移

#### Scenario: 超过毫秒精度被拒绝
- **WHEN** 请求提交超过 3 位小数秒的时刻
- **THEN** 返回 `VALIDATION_FAILED`，不静默截断为毫秒
