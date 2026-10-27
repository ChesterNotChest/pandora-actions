## Why
PR #45 的 specs 作业在 OpenSpec 1.14.1 strict 下因保存要求正文超过 500 字符而失败。本地 1.13.0 只给信息，未阻止提交。

## What Changes
- 精简正式日志保存要求的措辞，保留全部行为限制。
- 使用与 CI 一致的 OpenSpec 1.14.1 验证，并执行同作业的基础设施检查。

## Capabilities
无业务行为变化，skip_specs；这是正式规格的等义精简，不增加 delta。

## Impact
仅规格与验证记录，无产品代码、接口或测试断言变更。
