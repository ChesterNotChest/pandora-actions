## MODIFIED Requirements

### Requirement: 展开页允许滚动并遵循三级返回

展开页 SHALL 允许纵向滚动；任务项仅在此层点击进入完整详情。详情返回 SHALL 回到对应展开页及原列表位置；展开页返回 SHALL 回到原四宫格。刷新 SHALL 复用原边界；删除/权限变化后不得展示无权内容。空/加载/失败 SHALL 按板块独立，不以其他板块或模拟数据顶替。

展开页与详情 SHALL 位于同一根 Navigator 栈最上层；详情 SHALL 为当前可见路由，覆盖外壳，不被遮挡，也不只在展开页下方切换。根 Navigator 命令式打开展开页时，详情 SHALL 用同一根 Navigator 命令式 push，不得在其下插入声明式 GoRouter 后依赖返回顺序。详情返回 SHALL 恢复展开页滚动偏移，展开页返回 SHALL 恢复四宫格版式与位置。

根 Navigator 路由在依赖作用域外，push 前 SHALL 捕获 `FieldPageDependencies` 并在新路由重供。展开/详情 SHALL 用该快照的真实详情/人员端口，不得 unavailable/空仓储/占位；详情须以真实内容可读为证，不只 `isCurrent`。

#### Scenario: 逐级返回

- **GIVEN** 用户从四宫格展开公司任务列表并滚动到中部
- **WHEN** 用户点击某任务进入详情，然后连续返回两次
- **THEN** 第一次返回仍是同一展开列表且滚动偏移不变，第二次返回仍是原四宫格，标题、格数与位置不变，不跳到其他板块

#### Scenario: 详情始终顶层可见

- **GIVEN** 用户已从四宫格打开带有数据的任务展开列表
- **WHEN** 用户点击列表中的任务
- **THEN** 完整任务详情是当前可见路由并占据顶层，底部导航和展开列表不遮挡详情，详情显示真实任务标题/起止内容而不是不可用占位，详情可以正常滚动；返回后展开列表仍在原滚动位置

#### Scenario: 依赖跨根路由仍可用

- **GIVEN** 生产同构的 `FieldPageDependenciesScope` 位于 GoRouter 根 Navigator 之下，外层还有一个 MaterialApp Navigator
- **WHEN** 展开页以 `rootNavigator: true` push 到外层路由，并在其中打开任务详情
- **THEN** 展开页与详情仍取得 push 前捕获的真实仓储快照，详情显示真实任务内容；不得得到 `FieldPageDependencies.none`、不可用仓储或假成功页面

#### Scenario: 权限变化或刷新失败后的返回

- **GIVEN** 任务详情打开期间该任务被删除、撤销关联或当前用户失去查看权限
- **WHEN** 用户返回展开页且展开列表重新读取
- **THEN** 展开页移除该无权任务，或在该板块原位显示真实刷新失败与重试；SHALL NOT 继续显示无权任务内容，也 SHALL NOT 因此丢失返回四宫格的路径
