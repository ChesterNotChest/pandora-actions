# standard--test-coverage Specification

## Purpose

定义 Java 与 Flutter 回归测试执行后的代码覆盖率记录、有效范围及基线使用方式，帮助团队发现缺少测试的代码；指标独立于测试断言和业务场景正确性，避免把报告数字当成验收完成。

## Requirements

### Requirement: 各端覆盖率分别报告
回归执行 SHALL 生成后端与前端各自的机器可读覆盖率报告，注明被统计的范围与排除项。行覆盖率 SHALL 报告已覆盖和总数；支持的分支覆盖率 SHALL 单独报告。未采集的指标 SHALL 标明缺席，不伪造为零或完全覆盖。

#### Scenario: 前端没有分支数据
- **WHEN** LCOV 只有行数据而没有分支记录
- **THEN** 展示真实行统计，分支指标标为未采集

### Requirement: 覆盖率报告必须来自有效执行数据
覆盖率采集或报告解析失败 SHALL 使相应检查失败；缺失、损坏或没有可统计代码的报告 SHALL NOT 被当成成功。生成代码的明确排除 SHALL NOT 扩展为排除普通业务代码。

#### Scenario: 没有执行数据
- **WHEN** 测试未产出可读取的覆盖率报告
- **THEN** 检查失败，不返回默认百分比

### Requirement: 初始基线不擅自形成阻断阈值
覆盖率 SHALL 先记录真实基线，初期只展示覆盖率与基线变化，不以未经确认的百分比阻断合入。后续阈值 SHALL 在独立变更中明确统计范围、指标与适用代码。

#### Scenario: 基线以后增加代码
- **WHEN** 新版本覆盖率低于初始基线但所有测试通过
- **THEN** 报告如实展示变化，初期不因此失败

### Requirement: 测试语义与覆盖率分别验收
测试 SHALL 验证业务输入输出及关键失败场景；覆盖率 SHALL 衡量运行代码范围。高覆盖率 SHALL NOT 代替断言、权限拒绝、状态转换和异常行为的测试验收。

#### Scenario: 执行了分支但没有验证结果
- **WHEN** 测试运行某条业务分支却未断言它的结果
- **THEN** 覆盖记录不能据此宣称该业务场景验收完成

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 初始基线不擅自形成阻断阈值、各端覆盖率分别报告、测试语义与覆盖率分别验收、覆盖率报告必须来自有效执行数据 |
| 公共能力 | Feature | [71163427 流水线、回归反馈与覆盖率](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163427) | 初始基线不擅自形成阻断阈值、各端覆盖率分别报告、测试语义与覆盖率分别验收、覆盖率报告必须来自有效执行数据 |
| 公共能力 | Story | [71163430 覆盖率如实报告且初期不设阈值](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163430) | 初始基线不擅自形成阻断阈值、各端覆盖率分别报告、测试语义与覆盖率分别验收、覆盖率报告必须来自有效执行数据 |
