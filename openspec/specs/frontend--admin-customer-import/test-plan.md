# frontend--admin-customer-import Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::六必需列忽略无关列`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::导入页首屏选择Excel并生成草稿`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::导入文件限制5MiB与只读首工作表`
- Assertion scope: 解析用例以会员备注为名称源，断言六列 source、errors 为空，并接受序号/会员名称/用户名称/收货人/地址等列缺失或非法且不进入六列；页面用例断言首屏有「选择 Excel」、点击后生成草稿并显示源行号和客户名称/到期日/金额/次数等字段值，不显示下单时间值及序号/用户名称/会员名称/联系方式/收货地址等无关列名，未预览/提交；文件限制用例断言超过 5 MiB 拒绝、只读第一个工作表。

#### Scenario: 缺少必需业务列

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列不生成草稿`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::重复必需列不生成草稿`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::空表头不生成草稿`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列显示错误且重选失败保留草稿`
- Assertion scope: 缺少任一必需列、重复会员备注或空表头时解析抛出 FormatException；重选缺少会员备注的文件时显示可恢复错误，保留原草稿，再次选择合法文件后错误消失。

#### Scenario: 空态不展示必需列清单与备注映射提示

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::空态不展示必需列清单与备注映射提示`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 尚未生成草稿的导入页仍显示「从 Excel 导入客户」标题、文件限制与只读取第一个工作表的说明和「选择 Excel」动作，不显示「必需列」标题、六列名清单及「会员备注将用作客户名称。客户备注可在草稿中单独编辑。」整句；空态用例断言选择缺少会员备注的文件后显示可恢复错误「缺少必需列：会员备注」且不生成草稿；`缺少必需列不生成草稿` 逐一移除六必需列并断言解析抛出 FormatException，覆盖选择文件后仍按六必需列校验。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::精确金额空日期显示且不展示下单时间`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::不展示下单时间且无会员名称列`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::空到期日排前且整行字段胜出`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::到期日相同比较下单时间与整行字段`
- Assertion scope: 保留金额原文 123456789.10，空日期按未知展示且早于有效日期。下单时间按上海墙钟转换为 UTC 毫秒并用于同名判新；`精确金额空日期显示且不展示下单时间` 通过 gateway 记录的 previewed/committed 行断言 `sourceOrderAt` 等于解析值并随预览/提交请求发送；草稿不显示下单时间表头或值，也不显示会员名称/用户名称等无关列名。
- Coverage note: `sourceOrderAt` 的后端写入由 `backend--customer-import` 的既有测试覆盖，本前端计划只映射随预览/提交请求发送。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::非法必需值阻断行`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注纯空白超长不回退`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::非法字段不得预览，排除后才允许其余行提交`
- Assertion scope: 空白或超长会员备注不回退，非法日期、金额、次数和下单时间各自定位到对应列。超精度金额保留原值并阻止预览和提交，排除错误行后仅发送有效行。
- Coverage note: 「不静默取整、四舍五入、转 0、猜测时区或回退到会员名称/用户名称」没有逐项负向断言；现有字段错误与阻止预览/提交断言覆盖拒绝行为，替代规则未单独断言。

#### Scenario: 会员备注映射名称而非备注

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注映射名称而非备注`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注不落入客户备注列`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注相同会员名称不同合组`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员名称相同会员备注不同分开`
- Assertion scope: 去除会员备注首尾空白后写入 name，忽略用户名称与会员名称，未编辑的 notes 不发送。新客户备注为空，既有客户备注取预览回填值。合组/分选用例断言会员备注相同而会员名称/用户名称不同的行同组选新、会员名称相同而会员备注不同的行分开，会员名称/用户名称不参与去重或匹配。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::同名到期日优先`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::空到期日排前且整行字段胜出`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::到期日相同比较下单时间与整行字段`
- Assertion scope: 较晚到期日胜出，空日期早于有效日期，同日期取下单时间较晚者，保留获选行全部字段。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突与完全相同折叠`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突排除后仅发送保留行`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突编辑到期日解除`
- Assertion scope: 现有折叠/冲突用例断言完全相同折叠为一行、不同金额产生冲突且不静默选择；排除用例断言冲突时预览禁用、X 排除一行后仅发送保留行；用例断言编辑到期日可解除冲突并重新预览。

#### Scenario: 会员备注合组与会员名称无关

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注相同会员名称不同合组`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员名称相同会员备注不同分开`
- Assertion scope: 会员备注相同而会员名称/用户名称不同时按客户名称合组并选新或冲突；会员名称相同而会员备注不同时分成不同组，不因会员名称相同而合并；均不使用会员名称/用户名称去重。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::排除最新行不回退，恢复后仅发送最新行`
- Assertion scope: 默认 included、只有点击 X 才排除；排除较新行后预览只发剩余行，恢复后重新包含原较新行并提交最新行，不回退到较早行。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::单元格编辑只改本行不影响其他行`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::不展示下单时间且无会员名称列`
- Assertion scope: 默认类型个人/备注空、既有类型/备注回填、无联系方式/地址列；编辑金额后同一行类型/备注不变且确认按钮禁用；用例断言只改当前行、另一行值不变；不展示下单时间且无会员名称列断言不显示下单时间表头/值及会员名称/用户名称/序号等无关列名。

#### Scenario: 会员备注不落入客户备注列

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::会员备注不落入客户备注列`
- Assertion scope: 客户名称列显示源会员备注，新客户备注为空，既有客户备注显示预览中的原备注。

#### Scenario: 草稿只使用预览投影

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_page_test.dart::草稿只消费预览投影不读取客户`
- Assertion scope: 通过真实管理端仓库和记录 HTTP 请求的测试客户端，核对回填的类型、备注、库内到期日；不出现库内下单时间；提交携带匹配 ID 和更新时间，未编辑的备注不发送。整个流程只请求预览和提交端点。

#### Scenario: 草稿不展示下单时间

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::不展示下单时间且无会员名称列`
  - [X] `pandora_actions/test/admin/customers/customer_import_page_test.dart::草稿只消费预览投影不读取客户`
- Assertion scope: 草稿表头与行内容不出现「下单时间（北京时间）」或源下单时间值；预览后既有客户行只显示「库内到期日 …」，不显示「库内下单时间」。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::X图标与客户匹配行色`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::首列X无小字但语义完整`
  - [X] `pandora_actions/test/admin/customers/customer_import_test.dart::无会员三色与绑定图标`
- Assertion scope: 唯一匹配行浅绿、未匹配无特殊底色；首列只有 X、4px、无可见小字、tooltip/语义与命中≥28；排除行有可见文字提示；用例断言不出现会员三色与绑定图标。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::创建、更新、跳过摘要
- Assertion scope: 提交前检查当前预览中逐行结果、库内到期日和错误。以新客户、较新和较旧记录核对仅提交未排除客户行，提交成功显示真实创建、更新、跳过数与跳过原因，清空草稿。

#### Scenario: 冲突或失败保留

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_page_test.dart::冲突或失败保留
  - [X] pandora_actions/test/admin/customers/customer_import_live_test.dart::冲突批次无部分写入
- Assertion scope: 同名歧义、同键不同内容、预览目标变化时检查批次未部分写入。普通失败保留草稿、X 和错误，无部分成功。FORBIDDEN 清空两区；退出或换账号关闭旧页，迟到选择、预览、提交均不回显。
- Coverage note: 通过 AdminImportLiveTest 启动隔离服务与 Flutter 联测，需比较提交前后数据，单凭页面提示无法确认原子性。

### Requirement: 导入工作区展示四项实时指标

#### Scenario: 真实计数与零值

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::真实计数与零值
  - [X] pandora_actions/test/admin/customers/customer_import_live_test.dart::核对来源计数与归档口径
- Assertion scope: 未选文件即读取四个原计数接口，断言值与返回一致、真实零为 0、常规数字 ≤32、窄屏换行可读，无任务、效率、绿墙、客户查询。受控数据中同时放入离职用户、逻辑删除部门/团队/目标和未删除已归档目标，核对四项实数。
- Coverage note: 通过 AdminImportLiveTest 启动隔离服务与 Flutter 联测。仅模拟返回值不能证明后端过滤，需联测已有数据源并核查未新增统计表或持久化快照。

#### Scenario: 刷新不影响导入

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::刷新不影响导入
- Assertion scope: 预览含备注、类型和排除的草稿，记录文件、滚动和请求。刷新只重读四项，刷新中有提示，显示本轮成功时间，文件、编辑、预览和位置不变，导入请求不增加；逆序完成旧请求不能回写。

#### Scenario: 指标部分失败

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::指标部分失败
- Assertion scope: 逐项模拟超时、拒绝和失败，验证无权与暂不可用分开，未改成零，其余计数可见且可选文件和预览。重试只读失败项，全失败无假时间。

#### Scenario: 会话与导入拒绝

- Test/check:
  - [X] pandora_actions/test/admin/customers/customer_import_metrics_test.dart::会话与导入拒绝
- Assertion scope: 离页、退出、换账号后旧读数和迟到结果不可见。导入预览与提交分别返回 FORBIDDEN 后仅保留无权态，两区均清空，管理端会话仍在。
