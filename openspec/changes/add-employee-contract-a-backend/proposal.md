# Proposal

## Why

员工劳动合同需在管理员人员工作区保存签约事实及私有 OSS 附件，并统一计算生效状态、合同重叠及到期提醒，避免以客户端日期或附件 Key 作为可信依据。

## What Changes

- 新增 employee_contract，保存签约事实、非空附件 Key 与不可逆停用事实；status 和剩余天数不落库。
- 仅管理员可查看/新增/停用/下载合同；APP 不提供劳动合同能力，其他已获 Web 准入的职位也无权。
- 上传仅支持真实 PDF，最大 20 MiB；先取得有效上传凭据，再提交完整表单，同员工未停用合同的闭区间不可重叠。
- 用业务自然日计算状态与 0–30 天的到期提醒，已停用记录和附件仍保留。
- 导出契约及 Dart 客户端；明确上传、提交、未知提交结果和无引用对象清理。
- 上传凭据的 HMAC 密钥由部署首次初始化自动生成并持久保存，后续启动复用，同一环境的多个实例使用同一份密钥。

## Capabilities

### New Capabilities
- `backend--employee-contract`：劳动合同记录、附件、状态、重叠及提醒。

### Modified Capabilities
- `backend--role-permission`：劳动合同独立矩阵与资源登记。

## Impact

依赖 `plan/oss-object-storage` 中 `add-oss-object-storage` 实施后的 services/shared/oss/OssStorage；本 change 不重做 OSS 基础、不建立 File 表或本地回退。A 负责迁移、后端、契约、MySQL/OSS 集成测试；B 负责 Web 右栏和到期提示。与客户会员合同是不同业务表及权限，禁止混用。
