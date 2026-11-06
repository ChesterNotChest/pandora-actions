# Test Plan

本文件只记录当前仍有效 delta 场景到实际测试的映射，不记录运行结果；实际历史命令、通过与跳过数量见 `verification.md`。

> 归档口径：`frontend--field-tag-management` 的随机配色/调色盘 delta 已被 `2026-10-25-journal-month-calendar-and-fixed-tag-palette` 取代。当前主规格要求固定十二色并禁止随机、调色盘和 HEX；该 delta 不映射到旧随机/调色盘测试，归档使用 `--skip-specs`。详见 [archive-review.md](archive-review.md)。

## frontend--field-home-expanded

### Requirement: 展开列表保留页面与条目留白

#### Scenario: 任务展开后更宽松

- Test/check:
  - [X] `pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层`
  - [X] `pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表`
- Assertion scope: 展开页列表 `padding` 为 16、每个任务卡 `contentPadding` 为 16、相邻卡片垂直间距约 12；任务卡仍可进入详情，详情为最上层路由且返回保留列表。

#### Scenario: 四格密度保持

- Test/check:
  - [ ] `pandora_actions/test/field/home/home_expansion_test.dart::四格预览保持紧凑内边距（待创建）`
- Coverage note: 该定位尚未创建；现有测试只断言展开页 16/16/12 与详情返回，没有逐值比较首页紧凑预览的 `padding`。同文件与既有首页布局用例只能间接证明预览仍可用，不宣称完整覆盖该 THEN。

#### Scenario: 展开任务信息分层

- Test/check:
  - [X] `pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层`
  - [X] `pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表`
- Assertion scope: 状态图标、名称、详情箭头在首行下方对齐；真实状态标签与截止日期位于名称下方；不伪造关联人；语义包含任务名称与状态；经卡片进入详情，详情为最上层路由且返回保留列表。

## 未映射 / 已过期场景（不是当前通过证据）

以下 `frontend--field-tag-management` delta 场景已被固定十二色主规格取代。它们不映射到当前测试，也不作为归档通过证据；保留在此是为了说明旧 delta 与当前合同的差异。

| Requirement | Scenario | 记录 |
|---|---|---|
| 新建标签自动选择易区分的随机颜色 | 参考后续分页 | 已过期：当前主规格禁止读取全部标签规避颜色，要求固定十二色 |
| 新建标签自动选择易区分的随机颜色 | 颜色密集 | 已过期：当前主规格禁止随机配色和色差选色 |
| 新建标签自动选择易区分的随机颜色 | 读取失败可恢复 | 已过期：当前主规格不读取全部分页颜色，不提供随机默认值重试 |
| 创建和编辑通过独立调色盘自选颜色 | 实时选色并确认 | 已过期：当前主规格明确 SHALL NOT 提供连续调色盘和 HEX 输入 |
| 创建和编辑通过独立调色盘自选颜色 | 取消不覆盖草稿 | 已过期：当前主规格以固定十二色直接选择，不保留调色盘草稿 |
| 创建和编辑通过独立调色盘自选颜色 | 手动允许同色 | 已过期：同色允许仍成立，但选择方式已改为固定十二色，不由本 delta 承载 |
| 创建和编辑通过独立调色盘自选颜色 | 无效 HEX | 已过期：当前主规格不提供 HEX 输入 |
