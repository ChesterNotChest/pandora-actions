# Proposal

## Why

APP 需要让创始人直接维护客户，让其他人员仅浏览本人被授权的资料，并在任务详情中管理已获授权客户的关联。

## What Changes

- 从“我的”进入客户列表与详情，不增加底部导航栏目；客户类型始终展示。
- 创始人在详情原位编辑基础资料，维护会员合同及工作人员授权；会员定义在客户列表的子流程维护。
- 普通人员和管理员只有查看入口，不呈现未授权字段、编辑或授权动作。
- 任务详情增加紧凑客户区、关联选择与解绑；使用 A 的接口，不把客户写入任务内容编辑/审核载荷。
- 所有限长输入在提交前按与后端一致的 Unicode 码点上限静态校验，失败保留输入。

## Capabilities

### New Capabilities
- `frontend--field-customer-list`：客户列表及会员定义维护子流程。
- `frontend--field-customer-detail`：客户详情、原位编辑、会员合同与授权。

### Modified Capabilities
- `frontend--field-profile`：客户列表入口。
- `frontend--field-navigation`：客户子路由与来源返回。
- `frontend--field-task-detail`：客户查看、绑定及解绑。

## Impact

依赖 `add-customer-a-backend` 的已定接口与生成客户端；可先按应用层端口写测试，真实联调必须在 A 合入后完成。用户已确认同组人员改版 preview.html 中的客户画面方向，最新口径为其他人员不可编辑、客户增加企业/普通类型。B 不另拟后端模型或修改权限矩阵。
