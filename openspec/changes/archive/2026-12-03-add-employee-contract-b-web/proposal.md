# Proposal

## Why

管理员需要在人员页连续查看员工资料、当前合同和历次签约记录，无须离开人员列表或在多层弹窗间切换。

## What Changes

- 员工右栏顶部提供“管理合同”，原位切到合同窗格；返回资料保留左栏搜索、筛选、排序和选中员工。
- 上方展示选中合同的事实、派生状态与授权下载，底部小表按开始日期倒序切换历史合同。
- 新合同在右栏填写；真实 PDF 上传成功且必要字段、长度及日期静态校验通过后才能提交。
- 只向管理员显示合同能力和 0–30 天到期提醒；APP 完全不增加入口、请求或字段。

## Capabilities

### New Capabilities

无；合同窗格仍属于人员管理同一页面。

### Modified Capabilities
- `frontend--admin-personnel`：劳动合同窗格、上传、历史选择、停用、下载与到期提醒。

## Impact

依赖 `redesign-admin-personnel-workspace` 的右栏及 `add-employee-contract-a-backend` 的契约/生成客户端；先两栏再接窗格，不恢复 personnel_detail_dialog。B 维护纯前端端口、适配器和交互测试，A 负责最终后端集成。用户已确认 preview.html 中的总体方向及顶部动作。
