# Tasks

## 1. 基线与统一配置

- [x] 1.1 保存改代码前首页、任务、日志、通知、登录的 classic 浅深截图，并建立实际路由/临时界面清单；用 `cheerful_route_inventory_test.dart` 验证清单与路由及非路由入口匹配（standard--frontend-visual-style / 员工端卡通快乐视觉变体 / 核心与次级页面统一呈现）。
- [x] 1.2 实现默认 cheerful、显式 classic/cheerful 与非法配置失败；新增并运行 `field_visual_style_test.dart` 的对应配置测试，记录程序切换用法（standard--frontend-visual-style / 员工端风格由程序统一配置 / 配置选择新旧风格、无效配置明确失败）。
- [x] 1.3 接入运行时控制器，维持 router/session/controller 身份；新增并运行 `field_style_state_test.dart` 验证双向切换的草稿、日期、会话、路由、加载数据和请求计数不变（standard--frontend-visual-style / 员工端风格由程序统一配置 / 运行时切换保留业务状态）。

## 2. 主题与共享组件

- [x] 2.1 添加 cheerful 浅深语义色板、轮廓、按钮与背景覆盖，保留 classic；新增并运行 `field_visual_style_test.dart` 的最终合成对比测试及 `cheerful_style_render_test.dart` 的统一组件、classic 基线对照用例（standard--frontend-visual-style / 两端共用视觉语言并适应各自操作环境 / 同一操作跨页面出现；员工端风格由程序统一配置 / 配置选择新旧风格；员工端卡通快乐视觉变体 / 系统深色与文字放大）。
- [x] 2.2 添加不参与命中/语义的小型原创装饰与有限动效；新增并运行 `cheerful_decoration_test.dart` 两项计划用例，核对装饰让位、真实头像、离线字体/图标/插画、减少动画、错误重试和无持续帧（standard--frontend-visual-style / 卡通装饰克制且资源本地化 / 有限空间与不同业务状态、离线与减少动画）。
- [x] 2.3 共享登录以参数应用员工 cheerful 装饰，保留 classic 留白；扩展并运行 `shared_login_page_test.dart` 三项映射用例，覆盖小屏/键盘/大字、认证失败关闭与唯一登录逻辑（frontend--client-entrypoints / 员工端登录表单下移并预留上方品牌区域 / 常规竖屏上方留白、键盘与小屏适配、新风格登录装饰与共享逻辑）。
- [x] 2.4 新增并运行 `field_style_isolation_test.dart` 两项映射用例，比较管理端原主题/几何/装饰缺席及跨页组件一致性，确认非法员工参数不阻止管理端启动（standard--frontend-visual-style / 两端共用视觉语言并适应各自操作环境 / 同一操作跨页面出现、管理端呈现业务表格）。

## 3. 页面统一与业务约束

- [x] 3.1 按清单应用新风格到所有员工页面、弹窗/面板/选择器，保留真实首页公司摘要及每日事项；运行 `cheerful_style_render_test.dart` 的逐页新风格和深色/窄屏大字用例，逐项记录适用状态与缺口（standard--frontend-visual-style / 员工端卡通快乐视觉变体 / 核心与次级页面统一呈现、系统深色与文字放大）。
- [x] 3.2 新增并运行 `field_style_business_contract_test.dart` 的首页任务用例，验证栏目、标签顺序与取色、状态、人员灰显与权限未变（standard--frontend-visual-style / 风格变化保持现有业务合同 / 首页与任务保持真实业务）。
- [x] 3.3 核对通知新样式并运行 `field_style_business_contract_test.dart` 的通知用例，验证后端读状态红点、处理灰显、时间/筛选、左滑同底/竖线及接口请求，风格切换不写状态（standard--frontend-visual-style / 风格变化保持现有业务合同 / 通知读处理状态与左滑操作）。

## 4. 首版截图审阅交付

- [ ] 4.1 从真实 Flutter 页面生成首页、任务列表、日志月历、通知列表及登录/详情/我的/选择器的390×844浅深与320宽大字截图，保留真实外壳，示例数据明确标注；逐页查看图片并把实际截图及未覆盖状态清单交给用户（对应 test-plan 全部视觉场景；不以设计效果图替代实际截图）。
- [x] 4.2 运行本轮必要的定向检查、Dart format、analyze、`git diff --check` 和 `openspec validate add-cheerful-field-style --strict`；核对代码差异仅属本范围，测试结果保存在日志，test-plan 仅按真实断言更新映射；等待截图审阅，不自动全量测试、提交或推送。

## Workflow follow-up

- 用户截图审阅通过后，按后续授权执行提交、官方 verify/sync/archive；官方 sync 成功后按 anvil-test-plan 维护两份主侧车，保留覆盖缺口，移除主侧车旧中文场景表。
- 如规划语义或映射需调整，先更新计划并重新独立审阅，再继续任务；审阅 verdict 不代表实现或测试通过。

## 本轮交付记录

- 定向测试215项通过，静态检查通过；实际截图索引：`outputs/style-review/index.md`。
- 4.1保留未完成：代表图片已人工查看，全部生成图片尚未逐张人工审阅，用户截图审核待完成。
- test-plan独立映射复审APPROVE，仅表示映射计划通过，不表示覆盖缺口消失。
- 当前环境未提供官方 verify skill，尚未执行官方 verify；不宣称已完成归档条件。

## 5. 我的页主题切换补充

- [x] 5.1 实现独立本机主题存储、恢复优先级与保存失败重试，接入同一可写控制器和员工端作用域，不改变认证、路由或业务依赖。
- [x] 5.2 修改密码下方添加同样卡片样式的主题开关，整行与开关原地切换一次，保存期间防重、异常提示和重试，支持浅深及窄屏大字。
- [x] 5.3 实现并运行 field_style_preference_test.dart 五项计划用例及必要回归、静态/格式/spec检查，生成并查看主题双向切换截图；保留真机持久化缺口，等待截图审阅，不提交推送归档。

- 主题开关本轮交付：285项相关回归通过；补强相邻间距断言后5项偏好测试再次通过，analyze/format/diff/spec检查通过。六张浅深/窄屏实际截图已查看并收录截图索引。真机跨进程存储与用户截图审核仍待完成；不提交、不推送、不归档。

## 6. 手账参考图视觉更新

- [x] 6.1 更新cheerful浅深色板，分离炭黑按钮与深蓝导航，统一粉蓝选中/开关及纸片细描边；classic/admin和标签颜色保持。
- [x] 6.2 以本地原创猫咪/星星/笔记本替换幼芽图案，登录/问候/正常空态适配，保留无命中无读屏和窄屏隐藏。
- [x] 6.3 实现三项cheerful_reference_style_test命名测试，运行必要对比度/旧版基线/状态/偏好回归和格式/静态/spec检查，生成查看实际截图；保留远端整合及真机缺口，不提交推送归档。

- 手账参考风格本轮：190项定向回归通过（含旧版截图基线、对比度、状态与偏好），analyze无问题，format/diff/spec检查通过。15张最新代表页截图均已人工查看，见 outputs/style-review/index.md 最新章节。窄屏大字按既有布局换行/横向滚动，装饰让位；未完成真机及全状态验收，最新远端dev未整合，用户截图审核待完成，不提交、不推送、不归档。

## 7. 更多页面卡通图案

- [x] 7.1 共享页眉添加独立图案槽位与宽度/字号/上下文隐藏规则，保留高度和操作触点；classic/admin不添加。
- [x] 7.2 日历月标题按剩余空间加星星，我的身份卡加小猫；首页登录沿用，密集正文与临时弹窗不堆叠。
- [x] 7.3 实现两项cheerful_page_art_test命名测试及必要定向回归/格式/analyze/spec检查，生成并人工审阅代表截图及全路由截图索引，保留远端整合/真机/全状态缺口，不提交推送归档。

- 多页面图案本轮：192项定向测试通过，analyze无问题，format/diff/spec校验通过。20路由×3模式实际截图见outputs/style-review/page-art.md，代表图片已人工查看；不是全部状态或真机验收，人员日历fixture保留失败态说明。远端业务整合、用户截图审核及全图逐张审阅仍待完成，不提交、不推送、不归档。

## 8. 差异图案与内容区手账处理

- [x] 8.1 实现本地七类motif、通用作用域和功能显式映射，保持状态与图案无命中/无读屏。
- [x] 8.2 内容标题/搜索独立插画槽、选定分区标记、默认普通卡片留白胶带、日志近期纸页和首页每日事项小图；classic/admin及业务色与布局约束保持。
- [x] 8.3 实现三项cheerful_stationery_test，完成必要回归、format/analyze/spec检查与实际浅深窄屏截图审阅；保持远端/真机/人员视图fixture缺口，不提交推送归档。

- 差异图案与内容区本轮：371项定向测试通过（含style、AI、通知、登录、共享组件及classic基线），analyze无问题，format/diff/spec通过。九个代表路由27张截图已生成，浅色及部分深色/窄屏代表图片已人工查看；见outputs/style-review/varied-art.md。已生成并重新打开/渲染检查9页27内嵌图PDF：output/pdf/员工端卡通主题_多图案与内容区版_20261113.pdf。所有状态、真机、远端整合和全部图片逐张审阅未完成，人员视图fixture缺口保留，用户截图审核待完成，不提交、不推送、不归档。

## 9. 任务归位、小装饰与浅色总图册

- [x] 9.1 任务图案归页眉、搜索全宽；卡片边角/分区/Home稀疏预览留白增加小装饰，保持隔离与空间规则。
- [x] 9.2 可选完整人员示例端口、新light_gallery三测试及旧stationery分支调整；生成浅色主次级/长页/交互截图与诚实清单。
- [x] 9.3 必要回归与静态/格式/spec检查；生成仅浅色总PDF，机械检查、重开渲染和人工查看，等待用户截图审核，不提交推送归档。

- 任务归位与总图册本轮：374项定向回归通过，analyze无问题，format/diff/spec检查通过。最终移除人员连续月历无意义滚底补图后，light_gallery三项再次通过。最终清单37张浅色截图，20主路由+7次级+共享选择器+9张长页/交互；人员77样例正常月周日，非生产接口联调。
- PDF：output/pdf/员工端卡通主题_浅色完整图册_20261113.pdf，20页、37张内嵌图，约2.10MB；机械检查核对目录/图数/浅色清单/尺寸/全页渲染，重新打开并查看总览及代表页，未发现文档排版缺陷。图片原始业务组合与真机尚未全量验收，最新dev尚未整合，用户截图审核待完成。不提交、不推送、不归档。


## 10. 鲜明手绘风格深化（仅计划，等待实现授权）

本轮仅完成规划；以下任务均未实施。场景均属于 `standard--frontend-visual-style` 的 Requirement「手绘主题鲜明且同页装饰有层次」，对应 test-plan.md 的六项未来映射。历史测试和图册不作为本轮实现证据。

- [ ] 10.1 对照场景「同页插画与装饰配色避免机械重复」建立稳定页面/板块预设与插图清单，落实 AI 五板块差异及同页预算；实现并运行映射的「同页预设稳定且AI板块图区分」，人工核对长页图案实际差异。
- [ ] 10.2 对照场景「工作区边缘装饰保留数据几何」增加适量表格及工作区边饰，保留搜索宽度、数据列、日期命中和横向滚动；实现并运行「工作区边饰与表格数据命中隔离」，检查装饰不拦截交互。
- [ ] 10.3 对照场景「纸纹背景静态离线且内容可读」实现本地静态低对比纸纹和边缘手绘，保留不透明内容面；实现并运行「手绘背景静态离线且合成对比达标」，检查实际合成颜色、稳定重绘及离线行为。
- [ ] 10.4 对照场景「微圆角框不改变档位和触点」采用既有 20/12/8dp 档位和表格外框，保持既有胶囊与经典版；实现并运行「微圆角容器保留几何触点和旧版」，检查文字、搜索和触点几何。
- [ ] 10.5 对照场景「卡通功能图标保持识别与语义」盘点 PaperGlyph 和直接 Material 图标，添加明确的卡通映射及未知图标回退；实现并运行「卡通图标保留语义动作尺寸与状态」，检查语义、回调、尺寸、危险/禁用状态及经典版隔离。
- [ ] 10.6 对照场景「风格变更不改变业务与交付阶段」实现并运行「鲜明主题代表页实际渲染」及映射要求的必要回归，检查主题切换和业务状态不变；更新浅色截图及 PDF，内部核对深色/窄屏，保留远端整合、真机及全状态缺口，用户截图审核前不提交。


## 鲜明手绘实现进度（2026-11-13）

用户已授权本节实现，并明确要求完成后不运行测试。本次实现代码覆盖固定分区预设、AI五板块图案/点缀、任务详情不同边饰、日志近期三种图案、通知详情独立信纸、普通卡片去重复贴纸、本地静态纸纹、表格/月历12dp外框及功能图标变体。办公主题与管理端不启用这些画法。Material图标映射清单见 `pandora_actions/lib/core/ui/cheerful_material_icon.dart`；标签圆点仍属业务色，不替换。

10.1—10.6 含运行测试或截图/PDF验收条件，故仍保留未勾选。本轮不运行测试、不调用截图测试、不生成新版图册，未来六个测试定位仍未创建；旧版374项与37张图片不能作为当前代码验证证据。仅做格式和静态检查；用户截图审核、远端整合、真机和全部组合状态缺口保留。不提交、不推送、不归档。

- 本轮静态检查：Dart format 已执行；Flutter analyze --no-pub 无问题；git diff --check 与 OpenSpec strict 校验通过。没有运行任何测试。


## 11. 纸片卡通强化（2026-11-14）

以下对应 standard--frontend-visual-style /「纸片卡通强化保持返回与内容清晰」。用户授权实现、不运行测试；含测试/截图条件的项在未验收前保持未勾选。

- [ ] 11.1 对照「个人十大返回位于左侧」将原动作移到leading，保留48dp、说明、回调和守卫；未来用「十大任务唯一左返回保留原动作」核对位置/目标/草稿。
- [ ] 11.2 对照「工作卡片有层次而数据区保持清楚」强化显式卡片纸面、单边饰、80×60槽位及显式整页空态，保留业务颜色/输入/数据区和classic/admin；未来用「纸片卡片差异与业务颜色隔离」及完整长页截图验收。
- [ ] 11.3 对照「背景纸纹在实际留白可辨」延长固定纤维并使用边缘曲线，保持alpha、间隔和不透明内容面；未来用「实际背景留白纸纹可见且内容面不透纹」及真实截图核对。


## 2026-11-14 纸片卡通代码进度

- 已实现：PageHeader显式leadingAction与十大任务唯一左侧返回，保留原HeaderAction回调/说明/启用状态和系统/页内守卫；AI/详情/资料/创建及日志编辑阅读语义卡片不透明粉彩纸面，描边纸签，主图槽在空间足够时80×60；表单不透明浅纸色；个人十大与历史日志整页空态显式opt-in书签图，局部/加载/失败/拒绝仍用原提示。
- 背景核实：原代码确有.03透明度、2.2dp短纤维，缩图几乎不可辨；现为8—12dp固定弧形纤维、28dp间隔、浅色.035/深色.025及边缘抽象曲线。内容面保持不透明，不为显纹透出正文背景。
- 已执行Dart格式化、Flutter analyze --no-pub（无问题）、git diff --check和OpenSpec strict校验（通过）。没有运行测试、截图脚本、构建或图册更新；本次效果尚未像素/截图验收。日志位于outputs/bold-style-analyze.log与outputs/bold-style-spec-validation.log。
- 11.1—11.3包含待测/截图条件，继续未勾选；新旧未来locator均未创建。不提交、推送或归档；未合入origin/dev，真机和组合状态缺口仍在。已有平台生成文件修改与其他本地内容保持。


## 12. 中性工作区与卡通背景边框

对应standard--frontend-visual-style /「中性工作区与卡通背景边框」；本次授权实现，不运行测试/截图，验收未完成前保留未勾选。

- [ ] 12.1 对照「普通工作面不染色」移除装饰性卡片/字段彩底、保留不透明surface与真实业务状态色；未来用「工作面中性不透明且真实业务颜色保持」验收。
- [ ] 12.2 对照「单幅场景在页面留白展示」接入本地单幅功能背景、员工登录/完整页眉和正文下方，不平铺无命中、窄屏降级、保留classic/admin；未来用「单幅功能背景可见且无命中语义及外部资源」和浅色长页截图验收。
- [ ] 12.3 对照「双线圆角边框保持几何和状态」实现固定手绘外轮廓，保留20/12dp、hairline/重点/错误/焦点及字段标签gap；未来用「手绘边框仅改画法保留尺寸触点和状态」验收。


## 2026-11-14 中性工作区实现进度

- 普通PaperCard和输入恢复不透明surface，移除preset整面.62染色与字段粉蓝底；日志近期卡的装饰性今日整卡浅黄也仅在cheerful恢复中性，保留今天标签、当前日期/选择标志。显式真实业务颜色、权限灰色和通知状态未改。
- 新增cheerful_scene.dart原创本地矢量单幅场景（花园小屋/山丘纸船/云间邮屋/星球山丘/窗边植物），由语义motif固定映射。FieldPageFrame与员工登录各只有一个覆盖完整Scaffold的背景实例；header透明至作品层，正文/输入/表格仍不透明。窄屏大字只留顶部场景，未下载资产或增加依赖。
- 新增cheerful_sketch_border.dart固定轻微不规则双线圆角，接入PaperCard、Material Card主题、工作框和输入OutlineInputBorder；保留20/12、原border占位、hairline=false/重点/焦点/错误语义，输入浮动标签gap仍由Material画，副笔仅在侧边/下边。背景和装饰无命中，无新增语义节点。
- 格式化、Flutter analyze --no-pub（无问题）、git diff --check及OpenSpec strict校验通过；日志outputs/neutral-scene-analyze.log、neutral-scene-validation.log。未运行测试、截图脚本、构建或PDF更新；仍需后续实际浅色截图、长页/深色/窄屏和触点验收，旧图片不作为本次效果证据。
- 12.1—12.3含待测/截图条件，保持未勾选；未来locator未创建。不提交/推送/归档；origin/dev未整合与真机/组合状态缺口保留，未覆盖已有本地内容。


## 13. 造型卡通边框

对应standard--frontend-visual-style /「造型卡通边框保持中性与交互」。本次实现但不运行测试/截图，含验收条件的项保持未勾选。

- [ ] 13.1 对照「语义分区固定使用不同造型」实现五种真实路径和固定语义映射，AI五卡各不同且去旧胶带叠加；未来用「五种造型和语义预设稳定且不叠重复边饰」及浅色长页图核验。
- [ ] 13.2 对照「花样只使用原边缘留白」接入卡片/Material Card，保留内容中性不透明、原border占位/尺寸/命中/状态和小空间回退；未来用「造型轮廓不侵入内容且命中几何保持」核验。
- [ ] 13.3 对照「字段与数据面保留功能线条」接入输入侧底花边、保留Material顶部gap及状态；工作外框只用缝线、不改单元格/日期/按钮标签；未来用「花边字段保留标签开口状态与表格数据格」核验。


## 2026-11-14 花样卡通框实现进度

- 实现scalloped邮票波浪、ticket票券侧口、notebook活页本、stitched裁角缝线、folded折角五种真实主轮廓及safe小空间裁角回退。AI五区分别票券/活页本/波浪/缝线/折角，其他卡按明确preset或family固定映射，不按顺序或标题猜测。
- PaperCard通过画笔填入原surface/真实业务颜色，不再绘制普通圆角底壳；透明border仍占原边框尺寸，原子控件clip、padding和命中包装不改。轮廓侧部<=3.5dp，折角按实际top/right留白再收缩且<=18dp；小尺寸/窄屏大字/边距不足用安全裁角。不叠加旧胶带trim，不恢复彩底。
- Material Card主题接同类票券造型；表格/日历工作外框用缝线，不改数据格线。输入顶部仍由Material绘制gap，侧/底改受限波浪，保持错误/焦点/禁用颜色和宽度，小字段原形回退；按钮与标签胶囊不改。
- 已运行Dart format、Flutter analyze --no-pub（无问题）、git diff --check及OpenSpec strict校验。未运行测试/截图脚本/构建/PDF更新。13.1—13.3含测试或截图条件，仍未勾选；未来locator未创建，旧图不是新造型证据。
- 用户截图审阅、远端dev整合、真机/组合状态仍待完成；不提交、推送或归档。

## 2026-11-14 用户授权全量测试记录

用户本轮明确授权运行全量测试，覆盖此前不测试阶段。Flutter 全量3334项全部通过（退出码0），analyze无问题、格式718文件0改动、diff检查通过。首轮7个旧测试适配失败已在保留行为断言的前提下修正并补跑，未修改生产代码。主题行双向切换、本机存储mock恢复/失败重试、保存防重、浅深窄屏大字、业务状态保持均通过；实际切换截图已人工查看。证据及边界见 `outputs/frontend-validation-20261114.md` 和最终全量日志。

OpenSpec全量69通过、1个本地头像evidence残留目录失败；本change通过，未改动该目录。未运行后端/MySQL、契约、发布构建或远程CI，真机原生持久化、未建立的新专项locator、全组合视觉及最新dev整合缺口仍保留。10—13节未完成条件未改为勾选；test-plan不写运行结果，不提交/推送/归档。

## 2026-11-14 分支发布授权

用户已审阅当前截图并明确授权将本版提交推送至新分支 `feat-cartoon-frontend`，不创建PR；随后明确选择仅提交推送、暂不归档。活动变更与未完成任务/覆盖缺口保留，不同步主规格。此前各阶段的不提交/不测试描述为历史阶段记录，当前提交与测试授权以本节及上一节为准。提交仅包含本变更实现、测试与OpenSpec/QUESTIONS；本地截图/日志、导出文件及原有平台注册文件修改不随提交。


## 2026-11-18 dev integration

- Merged origin/dev `28284678` into feat-cartoon-frontend. Preserved local cartoon frontend and theme switching; non-frontend files follow dev, except this theme change documentation.
- Restored dev route-origin scope and action labels in classic mode; reconciled header, calendar action and tag-removal interfaces.
- Flutter analyze: no issues. Dart format: 721 files unchanged. Targeted navigation/theme/annotation tests: 69 passed. Style suite: 145 passed initially; its remaining classic baseline check passed after updating the baseline against pure dev.
- All 10 classic screenshots match pure dev byte-for-byte with identical fixture data and viewports. Golden assets now track dev 28284678. No backend/full regression or physical-device verification performed in this merge; remaining acceptance gaps stay open.
- Local merge only; no push, PR or archive. Earlier latest-dev integration gap is resolved for the above commit.

## 2026-11-18 PR发布授权

用户明确授权在feat-limit-phonenum分支连同资料/个人任务置顶变更一并提交推送，创建向dev合并的PR并说明卡通画风；覆盖此前仅推送不建PR的阶段限制。此前选择的暂不归档及尚未完成的实机/组合验收缺口保留，不伪造验收或同步主规格。
