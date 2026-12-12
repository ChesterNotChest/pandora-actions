# Test Plan

截图检查：在 `pandora_actions` 运行 `flutter test test/admin/ui_audit/admin_pages_screenshot_test.dart`，并扩展该测试生成登录、首页、人员、合同、组织、部门归档、目标、目标归档、日志和任务历史共十个状态在 1600×1000 的截图；逐张对照 `openspec/reference-assets/admin-industrial-editorial.png` 检查布局、色彩、标题、分隔线及控件层级，提交用户审核。1600×900 额外检查日志七个筛选同排、目标十条及底部操作同屏。窄屏、放大字体和深色检查内容可读与操作可达。截图生成与人工审核均待实施，截图本身不证明功能正确。

## frontend--admin-reference-appearance

### Requirement: 管理端参考图视觉

#### Scenario: 浏览管理端

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::adminNavigationPreservesPermissionAndData
- Assertion scope: 以允许和拒绝两种权限进入各页，核对真实数据可见范围；对列表执行筛选、排序、翻页和返回并核对结果。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 登录和首页

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::loginAndHomeRenderRealMetrics
- Assertion scope: 输入凭据并提交后进入首页；断言五项数据来自注入响应、数字字号不超过32，品牌和表单双栏、指标及热力图可见。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 人员及合同

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::personnelSelectionAndContractActions
- Assertion scope: 搜索人员并选择列表行，核对详情跟随选择；切换合同视图核对所属人员、合同数据与权限受限操作。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 组织及部门归档

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::organizationSelectionAndArchiveDialog
- Assertion scope: 展开部门并核对成员，打开归档弹窗并选择条目，断言详情与选择对应、无权限动作不可执行。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 目标与归档

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::goalConfigurationAndArchiveNavigation
- Assertion scope: 变更目标配置并保存，断言响应数据刷新；进入归档再返回，核对列表记录与返回路径。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 系统日志及任务历史

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::auditFiltersAndHistoryVersionSelection
- Assertion scope: 提交日志日期筛选并核对请求与结果；选择任务及版本，断言版本详情与选中记录一致。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 展开日志

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::auditDetailRedactsAndReflows
- Assertion scope: 展开日志核对元信息与前后快照；宽屏并排、窄屏堆叠；复制结果不含密码和令牌。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

#### Scenario: 查看运行环境

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_regression_test.dart::legacySystemRouteShowsNotFound
- Assertion scope: 访问旧系统信息地址，断言显示未找到且日志路由仍可用。
- Coverage note: 具名测试待建立；静态布局和视觉相似度由十画面截图及用户审核补充。

## standard--frontend-visual-style

### Requirement: 两端共用视觉语言并适应各自操作环境

#### Scenario: 同一操作跨页面出现

- Test/check:
  - [ ] pandora_actions/test/field/style/cheerful_style_render_test.dart::同类组件在员工端各页面使用统一风格
  - [ ] pandora_actions/test/field/style/field_style_isolation_test.dart::管理端跨页同类组件保持统一基线
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::同一操作跨页面出现
- Assertion scope: 分别在员工端 classic、cheerful 及管理员浅色的两个页面渲染同类按钮，比较同一端同一风格的色彩、字重、轮廓、圆角和焦点态。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 管理端呈现业务表格

- Test/check:
  - [ ] pandora_actions/test/field/style/field_style_isolation_test.dart::员工风格配置不改变管理端主题和布局
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端呈现业务表格
- Assertion scope: 切换员工端 cheerful 后打开管理员人员及组织表格，断言桌面布局和管理员主题保持，未出现员工端插画与底部导航。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 浅色与深色主题使用同一组语义角色

#### Scenario: 系统切换深色

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::系统切换深色
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::系统切换深色
- Assertion scope: 在两端输入未保存文本并滚动后切换深色，断言页面、文本和滚动位置保留，暖炭背景、暖浅文字和深色粉彩角色来自深色主题，无浅色残块。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 两主题显示同一任务

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::两主题显示同一任务
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::两主题显示同一任务
- Assertion scope: 以同一任务和标签分别渲染两端浅深色，断言状态名称和业务含义不变、角色映射一致、实际主题色值不同且文字可读。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 以温暖中性色和柔和粉彩建立色彩层级

#### Scenario: 页面整体观感

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::页面整体观感
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::页面整体观感
- Assertion scope: 分别渲染员工端首页、列表、表单的浅深色，以及管理端对应浅深色页面；检查背景和文字角色、对比度及辅助色，人工并排比对避免色块压过正文。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 颜色不被推断成业务规则

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::颜色不被推断成业务规则
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::颜色不被推断成业务规则
- Assertion scope: 以相同状态但不同标签色、相同标签色但不同状态分别渲染两端任务；断言状态文字取真实状态而非装饰颜色，人工核对无新增状态含义。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 轮廓层级用于建立重点而不围住全部数据

#### Scenario: 重点与普通信息并存

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::重点与普通信息并存
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::重点与普通信息并存
- Assertion scope: 分别渲染两端浅深色含主按钮与列表的页面，检查主操作边界、普通行分隔线和文字对比；截图人工比较视觉重量。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 手绘图标位于列表中

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::手绘图标位于列表中
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::手绘图标位于列表中
- Assertion scope: 在员工端及管理端深色列表渲染不同图标与长短文字，断言文字基线及行对齐、命中范围不随轮廓变化；截图人工核对手绘图标形态。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 图标采用同一系列的手绘轮廓语言

#### Scenario: 导航图标并排展示

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::导航图标并排展示
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::导航图标并排展示
- Assertion scope: 渲染员工端浅深色与管理端浅深色导航，逐项核对入口文字与既有导航一致；同主题图标线宽、填色与密度人工比对。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 复用参考图风格

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::复用参考图风格
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::复用参考图风格
- Assertion scope: 检查两端导航素材清单及构建产物，确认不包含参考图裁切的角色、广告或图标；截图人工比较自有图标的风格。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 组件状态在轻松外观下仍清晰且一致

#### Scenario: 输入失败

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::输入失败
- Assertion scope: 提交空必填字段，在员工端和管理端分别断言字段附近出现错误文字，焦点可定位，错误不被装饰遮挡。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 管理端键盘操作

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端键盘操作
- Assertion scope: 在管理员表单按 Tab 将焦点依次移至输入及按钮，断言焦点指示清晰且操作可用。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 圆角与间距使用有限的统一档位

#### Scenario: 两端文字动作按钮采用胶囊外形

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::两端文字动作按钮采用胶囊外形
- Assertion scope: 除「共享紧凑卡通动作按钮」覆盖的员工端按钮及管理端浅色工业编辑视觉例外外，按钮两端均为半圆，圆角半径随按钮高度取一半，保留既定颜色角色、动作文字与交互语义
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 多个页面并排检查

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::多个页面并排检查
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::多个页面并排检查
- Assertion scope: 分别渲染两端各两个页面的卡片与按钮，测量同主题同用途组件间距和圆角相等；对紧凑组件检查尺寸差异符合用途。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::任务表格标签使用有界紧凑尺寸
  - [ ] pandora_actions/test/field/style/industrial_editorial_isolation_test.dart::任务表格标签使用有界紧凑尺寸
- Assertion scope: 在员工端任务总表渲染两个标签，测量字号12、行高1.3、水平内边距6、垂直内边距1、间距4/2和圆角8；另核对共享标签及日历未继承此例外。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

### Requirement: 管理员 Web 工业编辑视觉例外

#### Scenario: 管理端浅色外观

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::管理端浅色外观
- Assertion scope: 在浅色管理员工作区检查背景暖白、选中导航黑底、主按钮矩形、表格分隔线可见；聚焦及禁用态可辨认，并核对深色仍使用原色板。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。

#### Scenario: 员工端不受影响

- Test/check:
  - [ ] pandora_actions/test/admin/ui_audit/industrial_editorial_style_test.dart::员工端不受影响
- Assertion scope: 分别渲染员工端 classic 和 cheerful 的浅深色按钮与导航，核对 classic 胶囊和 cheerful 紧凑卡通按钮各自的原色彩与轮廓；切换管理员浅色主题后两种员工端样式均不变。
- Coverage note: 此具名测试待实现；视觉外观还需依上述截图流程人工比对。
