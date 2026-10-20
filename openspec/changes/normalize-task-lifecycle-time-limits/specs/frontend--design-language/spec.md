# Spec Delta

## ADDED Requirements

### Requirement: 时刻按配置业务时区转换与显示

两端 SHALL 使用部署配置的同一 UTC offset（后端 `BUSINESS_ZONE`、前端 `PANDORA_TIME_ZONE`，默认 `+08:00`）把 API 的 UTC 毫秒时刻转换为业务墙钟显示、编辑与日期选择；SHALL NOT 使用设备本地时区。`YYYY-MM-DD` 日期字段 SHALL NOT 被时区偏移。配置非法 SHALL 明确失败，SHALL NOT 静默回退或使用设备时区。

#### Scenario: UTC 时刻显示为业务时区
- **WHEN** API 返回 `2026-10-01T00:00:00.000Z`，前端配置为 `+08:00`
- **THEN** 界面按业务时区显示为 `2026-10-01 08:00`，不显示 UTC 零点或设备本地时间

#### Scenario: 日期字段不偏移
- **WHEN** API 返回业务日期 `2026-10-01`
- **THEN** 界面仍显示 `2026-10-01`，不因时区转换变成前一日或后一日

#### Scenario: 日期选择保留业务时刻
- **WHEN** 用户通过日期选择器只修改日历日
- **THEN** 该记录已有业务时刻保持不变，仅日期部分改变

#### Scenario: 非法配置明确失败
- **WHEN** 前端业务时区配置不是合法 UTC offset
- **THEN** 应用明确失败或拒绝启动相关功能，不回退到设备时区或静默使用 +08:00
