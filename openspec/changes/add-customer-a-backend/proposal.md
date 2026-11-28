# Proposal

## Why

客户资料需要独立于任务和组织层级授权，避免审核人或管理员因其它资源权限取得客户信息。以五张表保存资料、会员事实和显式关联，为 APP 提供按字段裁剪的同一接口契约。

## What Changes

- 新增客户、会员、客户会员、客户用户、客户任务五表及各自领域；客户类型为企业/普通，不在客户表重复保存会员 id。
- 创始人查看/编辑客户为 mng；其他人员含管理员查看为 slf、编辑为 stp。会员定义、客户会员记录及客户用户授权仅创始人维护。
- 任务客户绑定/解绑同时核验任务当前 edit 和本人客户用户关系，直接生效，不进入任务审核或产生任务重审。
- 后端在分页、计数和序列化前执行客户范围与五项 bool 过滤；生成 OpenAPI 和 Dart 客户端，交给 B 分工接入。

## Capabilities

### New Capabilities
- `backend--customer`：客户基础资料、客户类型、权限投影与字段校验。
- `backend--membership`：会员定义及权益内容。
- `backend--customer-membership`：合同编号、签订日期、资格期间。
- `backend--customer-user`：本人显式关联与五项查看范围。
- `backend--customer-task`：任务客户绑定、解绑及查看交集。

### Modified Capabilities
- `backend--role-permission`：客户和会员矩阵与可扩展资源登记。

## Impact

新增五个实体、对应领域仓储及 Service；权限配置追加迁移，不修改旧业务数据。A 负责契约、生成客户端与跨任务权限集成测试；B 只实现 APP。双方分工和接口以本 change 的 design.md 为共同依据，不复制后端规格。与人员改版、劳动合同无实现依赖。
