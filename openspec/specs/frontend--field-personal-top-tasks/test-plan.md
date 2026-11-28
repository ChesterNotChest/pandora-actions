# frontend--field-personal-top-tasks Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 视图栏内个人十大任务

#### Scenario: 从视图页眉进入

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入后底部仍选视图，地址是视图栏子路由
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::个人十大任务已接真实页面：视图栏子路由、底部仍选视图
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：push 视图栏子路由，底部仍选视图
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口
- Assertion scope: 三条导航用例断言从视图页眉进入后地址是视图栏子路由、底部仍选中视图且真实页面在场；页面用例断言页面没有创建、全任务筛选或过滤文字。

#### Scenario: 编辑名单与顺序后切到日志再返回

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::进入十大任务不会丢日志草稿
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::切到日志再从底部回视图，落在 /calendar 且草稿页仍保活
- Assertion scope: 删除和拖动后的未保存名单与顺序在切到日志并重新进入后仍在，未保存提示仍在；日志草稿也保持；切回视图落在 /calendar 且页面 State 保活。

#### Scenario: 编辑中跨底部栏或进出详情

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::返回视图后再进入：未保存名单与顺序草稿仍在
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情从十大任务 push 后返回，仍在十大任务且草稿不丢
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::任务详情压在外壳之上，返回后来源栏与十大任务原样保留
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::经外壳动作 push 打开详情并返回：未保存的草稿名单与顺序保持
- Assertion scope: 切换底部栏与进入详情再返回时，名单草稿、顺序、编辑态与未保存提示保持，来源栏和页面 State 不被重建；页面用例还断言详情经 push 压在来源页上且未隐式写入。

### Requirement: 从本人有效关联任务中选择

#### Scenario: 非关联任务不可选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::tasksCreatedButNotAssignedAreExcluded
- Assertion scope: 员工自己创建但未关联的任务不在候选与名单中，尝试选入返回 NOT_FOUND。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

#### Scenario: 无查看权限不入候选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::unviewableAssignedTasksAreExcluded
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::rejectsUnviewableTask
- Assertion scope: 关联任务无查看权限时不出现在候选与名单；直接选入返回 FORBIDDEN。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

#### Scenario: 候选超过十条

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::分页可达全部候选：以显式 hasMore 为准，不因名单上限截断
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响
- Assertion scope: 候选分页加载 15 项后 hasMore 为 false 且只请求 offset 0/10；页面在已有 10 项时拒绝第 11 项并给出上限文字，第 12 项仍可到达。

#### Scenario: 普通员工无编辑权可选

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TaskUserTest/TaskUserServiceTest.java::employeeCanSelectAssociatedViewableTaskWithoutEditPermission
- Assertion scope: 员工可查看且已关联但无编辑权限的任务出现在候选，且可保存至个人名单。
- Coverage note: 服务层测试使用内存仓储与可配置权限替身。

### Requirement: 名单最多十条

#### Scenario: 允许十条

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单
- Assertion scope: 十项名单提交成功，保存调用携带 t1..t10，仓储按同一顺序持久化，控制器回到未修改状态；新建控制器读取同一仓储时顺序一致。
- Coverage note: 仓储为测试替身。

#### Scenario: 拒绝第十一条

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::超过十条的提交被整体拒绝，且不发出写入请求
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::第 11 条勾选被拒绝并给出明确文字，候选列表不受上限影响
- Assertion scope: 十一项草稿保存返回 false、没有写入调用、错误文字含“最多 10 项”且草稿仍为十一项；选择页勾选第 11 项时数量保持 10/10、显示上限文字，候选列表仍可到达第 12 项。

### Requirement: 名单与顺序持久保存

#### Scenario: 退出再进

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::保存提交当前草稿顺序，成功后采用服务端已持久化结果
- Assertion scope: 保存提交当前草稿顺序，成功后以服务端回显为准并清除未保存状态；新控制器重新读取同一仓储时得到同一顺序。
- Coverage note: 仓储为测试替身，未覆盖真实服务端或设备重启。

#### Scenario: 更换设备

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::没有未保存修改时刷新采用服务端名单与顺序（换设备一致）
- Assertion scope: 替身仓储的已保存顺序从 t1,t2 改为 t2,t1 后，无本地修改的刷新采用新的名单与顺序并回到未修改状态。
- Coverage note: 使用替身模拟其他设备变更，未执行跨设备验证。

### Requirement: 展示顺序由本人指定

#### Scenario: 按选择顺序

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::存续条目保持相对顺序，新增按本次勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::跨分页勾选保留，确认后存续保序、新增按勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::确认选择保留存续条目相对顺序，新增按传入顺序追加
- Assertion scope: 选择页控制器按“t2 移出、t5/t4/t6 勾选”的次序生成 `t1,t3,t5,t4,t6`；页面确认后编辑页显示 `t2,t5,t22`，原存续项在前、新增项按勾选顺序追加；个人名单控制器接收选择结果后草稿为 `t3,t1,t4,t9`。
- Coverage note: 选择顺序由控制器和选择页两条路径分别断言，没有单条用例同时覆盖“三次点选任务行→保存→重新进入”的完整端到端流程。

#### Scenario: 显式重排

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::长按把手拖到别的落点后松手：本地顺序更新，保存才持久化
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::长按把末项向上拖到首位：顺序上移，保存持久化该顺序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::保存提交当前草稿顺序，成功后采用服务端已持久化结果
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::允许保存十条，并按服务端已持久化顺序再次读到同一份名单
- Assertion scope: 真实把手拖动分别产生 `t2,t3,t1` 与 `t3,t1,t2`，保存前没有写入、保存调用与仓储持久化顺序一致；控制器保存后采用服务端回显顺序，新控制器重新读取同一仓储得到同一顺序。
- Coverage note: “再次进入仍保持新序”由控制器重建读取覆盖，没有单条“拖动保存后重建页面”的端到端用例。

### Requirement: 编辑名单通过左侧把手拖动排序并以圆形叉号移出

#### Scenario: 通过把手调整顺序

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::长按把手拖到别的落点后松手：本地顺序更新，保存才持久化
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::长按把末项向上拖到首位：顺序上移，保存持久化该顺序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::从行内容发起的拖动只滚动，不重排也不进入详情
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::在行内文本上起的纵向拖动不重排、不跳详情
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::按落点取序，越界不动，并播报新位置
- Assertion scope: 长按左侧把手可纵向重排并落位，保存前只改本地草稿；从行内容/标题文本发起的拖动只滚动，不重排、不进入详情、不写服务端；控制器按落点取序并对越界返回 false，同时播报新位置。
- Coverage note: 未断言“上移/下移”文字按钮不存在；页面结构使用把手，测试以把手可用与内容拖动不重排证明主路径。

#### Scenario: 通过圆形叉号移出

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::圆形叉号只改草稿：不调用服务端，保存后才持久化
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::移出只改草稿：不写服务端、不改服务端基线
- Assertion scope: 点击圆形 X 后行从草稿消失、出现未保存提示且没有写入；保存后只提交剩余项；移出后任务仍在候选中且复选框为未选，可重新选择；控制器同时断言服务端基线未变并播报关联保留。
- Coverage note: 服务端基线不变由控制器用例断言；页面用例只证明候选中可再次选择。

#### Scenario: 拖动取消或保存失败

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::拖动取消恢复拖动前顺序，不触发详情与保存
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::保存失败保留本地顺序并明确提示未保存，不宣称已保存
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::保存失败保留本地顺序并明确提示未保存，不宣称已保存
- Assertion scope: 取消拖动后恢复原序，不产生保存、详情或未保存提示；重排后保存失败时保留本地顺序与未保存提示，显示服务端冲突文字，不写成功状态。
- Coverage note: 取消拖动与保存失败分别断言，没有把两者合成一个用例。

### Requirement: 编辑模式以已选名单为主要区域

#### Scenario: 进入编辑模式

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开
- Assertion scope: 编辑区显示已选项的把手和移除按钮、末尾添加入口；候选列表与候选条目不在编辑页并列铺开；首帧布局完成后把手监听器已启用。

#### Scenario: 小屏或大字下查看全部条目

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::小屏加大字：不压缩行高，靠单一纵向滚动区到达全部条目
- Assertion scope: 360×560、1.6 倍字号的十条名单只有一个纵向 ListView，反复真实拖动后滚动偏移大于 0，第 10 条进入已构建范围，可见条目仍保持名单相对顺序。

#### Scenario: 拖动期间区域高度不变

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::拖动期间已选名单区域高度不变
- Assertion scope: 拖动过程中名单区域尺寸与拖动前相同；松手后区域高度只减去未保存提示的真实高度，没有因拖动自行展开或折叠。

#### Scenario: 取消编辑后的未保存顺序

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::编辑模式先完成布局才接受拖动，退出编辑保留未保存顺序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::未修改时保存不写入；编辑模式可取消但不丢弃未保存顺序
- Assertion scope: 进入编辑先置 `isDragArmed=false`，布局完成后才允许拖动；退出编辑后草稿顺序仍为 `t2,t1`、`isDirty` 仍为 true 且播报未保存；页面取消编辑后，已移出的 t1 仍不在草稿中、未保存提示仍在，未修改时保存不写服务端。

### Requirement: 任务选择列表展示本人全部有效关联且可查看的任务

#### Scenario: 已入选条目仍在列表中

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::候选包含已入选条目，不被「已入选」过滤
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::已入选条目预先勾选、显示已选数量、不被过滤掉
- Assertion scope: 候选列表同时含已入选的 t1 与未入选的 t2；t1 预先勾选、t2 未选，已选数量为 1；页面显示已选 2/10 且已入选的 t1、t3 候选行仍在列。

#### Scenario: 范围不扩大

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::候选范围不扩大：只呈现本人有效关联且可查看的条目
- Assertion scope: 候选页只渲染 t1、t2 两条关联候选，不出现 t3 或“全公司”浏览入口。
- Coverage note: 测试替身直接提供候选集合，未在 UI 层重新验证服务端关联/查看权限过滤；服务端范围由 `TaskUserServiceTest` 的关联与查看权限用例覆盖。

#### Scenario: 分页可达全部

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::分页可达全部候选：以显式 hasMore 为准，不因名单上限截断
- Assertion scope: 15 项候选以每页 10 项分两页加载，第二页 offset 为 10，加载后共 15 项且 hasMore 为 false；名单上限未截断候选读取。

### Requirement: 勾选选择结果经确认回写个人名单草稿

#### Scenario: 预先勾选与已选数量

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::进入时当前名单全部预勾选并显示已选数量
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::已入选条目预先勾选、显示已选数量、不被过滤掉
- Assertion scope: 进入选择会话时当前名单 t1、t3 预勾选、t2 未选，已选数量为 2；页面显示已选 2/10，t1 复选框为选中、t2 为未选。
- Coverage note: “选中状态不只靠颜色”未单独断言颜色/形状；现有断言读取复选框的 `value`，未覆盖视觉差异。

#### Scenario: 跨分页勾选保留

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::跨分页勾选保留，确认后存续保序、新增按勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::存续条目保持相对顺序，新增按本次勾选顺序追加
- Assertion scope: 第一页选中 t5、取消 t1 后滚动加载第二页，已选数量仍为 2/10；再选第二页 t22 后数量为 3/10，确认得到 `t2,t5,t22`；控制器用例在加载第二页后继续勾选 t6，合并结果仍保留前页勾选。
- Coverage note: 页面用例的跨页断言以候选 offset 数量和可见计数为证据；没有逐页核对每一条已选条目的内部集合。

#### Scenario: 确认与取消

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::跨分页勾选保留，确认后存续保序、新增按勾选顺序追加
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::取消返回不改变进入选择前的名单与顺序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_controller_test.dart::取消会话不改动已确认结果，重新进入按当前名单重新预勾选
- Assertion scope: 确认后选择页关闭，编辑页名单为存续项在前、新增项按勾选顺序，且出现未保存提示；取消后名单仍为 `t1,t2`、未保存提示消失且没有写入，重新进入按进入前名单重新预勾选。
- Coverage note: 取消返回还断言选择页的 PopScope 在打开时拦截系统返回、关闭后恢复，未覆盖系统返回键实际触发取消。

#### Scenario: 确认不等于已保存

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_picker_page_test.dart::确认不等于已保存：保存后才写入服务端
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::确认选择保留存续条目相对顺序，新增按传入顺序追加
- Assertion scope: 确认后 `saveCalls` 仍为空；点击保存后只提交一次 `t1,t2` 并清除未保存提示。控制器在应用选择后 `isDirty=true` 且播报“尚未保存”。
- Coverage note: 页面用例只以没有写入调用和未保存提示表达“未保存”，未断言服务端旧名单未被改写。

### Requirement: 拖动落点明确并跨可视范围自动滚动

#### Scenario: 落点可辨识

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::拖动中被抓起行以浮层与重点轮廓标出，松手后撤销
- Assertion scope: 拖动中被抓起行以独立浮层呈现，浮层带 2 像素主文字色轮廓，松手后浮层消失。
- Coverage note: **部分覆盖**：只断言被抓起行的浮层与轮廓，没有断言插入线或占位缝隙表达落点，也没有断言落点不只靠颜色；该 THEN 的落点表达仍无自动化证据。

#### Scenario: 拖到可视范围之外

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::拖到可视范围之外时边缘自动滚动，松手按当前落点取序
- Assertion scope: 拖到名单下边缘后轮询 900ms，滚动偏移大于 0；松手并保存后提交包含全部 10 项、无重复，t1 落到持久化顺序末尾，证明按松手时落点取序。

#### Scenario: 松手按当前落点取序

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_drag_test.dart::拖到可视范围之外时边缘自动滚动，松手按当前落点取序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::按落点取序，越界不动，并播报新位置
- Assertion scope: 边缘自动滚动过程中落点随滚动移动，松手后 t1 位于提交顺序末尾而不是起始位置；控制器对普通落点返回新序，对越界落点返回 false 且保持原序。
- Coverage note: 页面用例只覆盖“拖到末尾并松手”的单一路径；未逐一构造拖到中间落点再松手的落点矩阵。

### Requirement: 不足十条与空状态

#### Scenario: 只有三条

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::footer 是虚线加号条目，不计入任务数量、不参与排序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::读取成功：按服务端顺序展示、显示计数、只读不显示编辑控件
- Assertion scope: 三条名单编辑列表的 `itemCount` 为 3、没有补入候选或占位任务，添加入口在列表末尾且不参与排序；两条名单只显示两条并显示“已选 2/10”，不伪造更多条目。
- Coverage note: 没有专门的“恰好三条只展示三条”用例；三条断言由 footer 用例的 itemCount 承担，页面可见性由两条名单用例承担。

#### Scenario: 空名单

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::空名单：空状态且不伪造条目
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::空名单是成功结果而非失败，页面据此呈现空状态
- Assertion scope: 空名单控制器为 ready/isEmpty 且无错误；页面显示“还没有个人十大任务”和编辑入口，没有任务条目、复选框或占位任务。

### Requirement: 关联移除后不再展示

#### Scenario: 关联被移除

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::关联被移除的条目刷新后不再展示，也不残留顺序占位
- Assertion scope: 名单 `t2,t3,t1` 刷新后服务端只返回 t3，草稿变为仅 t3，草稿数与服务端基线长度都为 1，没有残留被移除条目的顺序占位。

#### Scenario: 仅取消展示

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::移出只改草稿：不写服务端、不改服务端基线
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::圆形叉号只改草稿：不调用服务端，保存后才持久化
- Assertion scope: 移出后草稿为剩余项，服务端基线仍包含被移出项、没有保存调用，并播报关联保留；页面再次打开选择列表时被移出任务仍在候选中且复选框未选，可重新选择。

### Requirement: 已关闭任务不自动替换

#### Scenario: 任务关闭

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_controller_test.dart::已完成任务照常展示，不自动替换也不自动补位
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::已完成任务照常展示、不自动替换；状态未识别按原文显示
- Assertion scope: 名单含已完成任务时照常展示并标为“已完成”；移出一项后刷新也不自动换入或补位；页面同时证明已完成任务保留原状态文字、未识别状态按原文显示且不伪造四状态标签。
- Coverage note: 页面用例只验证静态展示；不自动替换/补位由控制器用例在移出与刷新后断言。

### Requirement: 标题可进入既有详情页

#### Scenario: 点击标题

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::注入回调时把任务 id 交给外壳
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::默认实现按 FieldRoutes.taskDetailPath 跳到 /task/:id
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::经外壳动作 push 打开详情并返回：未保存的草稿名单与顺序保持
- Assertion scope: 点击标题把任务 id 交给注入回调；无回调时走默认 `/task/:id` 路由并渲染详情；经外壳 push 后详情在场、来源页保留在路由栈，返回后编辑态、草稿顺序与未保存提示仍在。
- Coverage note: 三个用例分别覆盖回调、默认路由和真实 push 返回，没有一条用例同时覆盖“默认路由 + 返回草稿”。

#### Scenario: 不承接创建与过滤

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::不提供任务创建与全任务筛选入口
- Assertion scope: 页面不出现含“创建”“筛选”或“过滤”的入口文字。
- Coverage note: 只按文字断言入口缺失，没有遍历页面可点击控件的操作清单。

### Requirement: 复用既有列表呈现

#### Scenario: 列表呈现

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::读取成功：按服务端顺序展示、显示计数、只读不显示编辑控件
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::360×800、1.3 倍字号：标题独占主行主要宽度，状态在次级行
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::真实任务标题原样保留，不按标题正则删改
- Assertion scope: 只读页按服务端顺序展示、显示“已选 2/10”，不显示把手/叉号；360×800、1.3 倍字号下标题占行宽 55% 以上、状态在标题下方、行高大于 56 且不显示内部任务 ID；真实标题原样显示，不出现“任务01”“Task01”等占位/序号。
- Coverage note: 视觉用例只断言标题宽占比与状态行位置，没有断言标准字号下“行高随文字及可用空间自适应”的全部边界；长名称完整可达由窄屏用例的 `find.text(longTitle)` 证明。

#### Scenario: 窄屏编辑长名称

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::360×800、1.3 倍字号：标题独占主行主要宽度，状态在次级行
- Assertion scope: 在编辑态的窄屏长名称行中断言标题占主要宽度、状态退到次级行、行高自然撑开，不显示内部任务 ID 或“任务 t1”占位；长标题原文可在页面找到。
- Coverage note: 同一用例已进入编辑态并存在把手/叉号，但没有分别断言这两个操作在 360 宽、1.3 倍字号下的命中范围；完整长名称也只用 `find.text` 证明在场，没有断言无省略。

### Requirement: 添加任务入口位于已选列表末尾

#### Scenario: 列表末尾添加

- Test/check:
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_page_test.dart::进入编辑后显示把手与叉号，候选不并列铺开
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::footer 是虚线加号条目，不计入任务数量、不参与排序
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::空名单进入编辑后仍能从末尾虚线条目进入选择
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_correction_test.dart::十条长标题滚到末尾可达虚线添加入口，保存与取消仍固定可见
- Assertion scope: 添加入口是名单列表 footer，位于最后一项之后、不计入 `itemCount`、不带拖动监听器；空名单进入编辑后仍显示该入口并可打开选择列表，选择回写后列表为 1 项且入口仍在；十条长标题滚到末尾后入口可命中，保存/取消按钮仍可见。
- Coverage note: 未覆盖“名单已满时从选择流程取消旧勾选并选择替换项”的完整交互；上限与重新勾选由“拒绝第十一条”和选择页用例分担。

### Requirement: 候选任务行整行使用首标签底色

#### Scenario: 候选行整行着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_test.dart::候选任务行整行标签底色 png
- Assertion scope: 选择列表渲染带有效首标签 `#AABBCC` 的候选 `tagged` 与无标签候选 `untagged`，分别读取最外层 `PaperCard.color`；带标签行等于 `AppColors.light.tagTint('#AABBCC')`。视觉用例在真实候选页渲染同一底色并写出 PNG，不以左侧色条或 chip 代替整行背景。

#### Scenario: 候选行无标签回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
- Assertion scope: 无标签候选行最外层 `PaperCard.color` 等于 `AppColors.light.tagTint(null)`，即共享中性回退；同一用例同时断言带标签与无标签两行，避免只看局部装饰。
