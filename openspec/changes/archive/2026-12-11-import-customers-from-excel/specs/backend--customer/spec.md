# Spec Delta

## ADDED Requirements

### Requirement: 客户源订单时间只读元数据

客户 SHALL 新增只读 `sourceOrderAt`（UTC 毫秒），仅由客户 Excel 导入按订单时间推导写入；普通客户新建/编辑 DTO MUST NOT 接受该字段，普通写请求 MUST 返回 VALIDATION_FAILED 并定位该字段且整单不写入。读回为 UTC 毫秒，不能被普通编辑反向改写。该字段是导入判新元数据，不改变既有会员到期日、权益返利和两个统计的维护权限。

#### Scenario: sourceOrderAt 只读

- **WHEN** 普通客户新建/编辑尝试提交 sourceOrderAt，或导入后读取该字段
- **THEN** 普通写请求返回 VALIDATION_FAILED 并定位该字段，整单不写入；只有导入可写入该元数据，读回为 UTC 毫秒且不能反向改写
