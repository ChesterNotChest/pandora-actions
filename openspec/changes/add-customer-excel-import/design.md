# Design

## Context

`CustomerDirectoryRoute` 当前只向创始人提供新建客户与会员目录两个页眉动作；`FieldCustomerListPage` 是一个无状态的列表壳，客户写接口都经 `CustomerRepository`。仓库没有文件选择或 Excel 解析依赖，也没有客户导入接口、OSS 上传或导入任务表。本轮只增加本机 `.xlsx` 选择、解码和原始结构预览，不触碰客户写链路。

现有客户业务字段边界为：名称 128、联系人 64、电话 11、地址 512、备注 2000 码点，电话为 11 位大陆手机号。这些边界只在后续确认列映射后才有意义；本轮预览不得用它们拒绝文件，也不得把任意首行当表头。

## Goals / Non-Goals

**Goals:**

- 创始人在客户列表可打开真实系统文件选择器，选择一个 `.xlsx`。
- 在本机解码并展示工作表名、原始行列、总行数和截断提示；空工作表也能看到 0 行结构预览。
- 明确显示「字段映射待确认，本轮不导入」，没有提交/导入按钮，没有成功态。
- 只对文件解码与内存安全设限；不猜表头、不套客户字段校验、不写任何业务表。
- 可在 widget/unit 测试中注入文件选择器与解析器；保持最少新增文件。

**Non-Goals:**

- 不确认或实现 Excel 列到客户/会员字段的映射，不创建客户、不写 `customer` / `customer_membership` / `membership`。
- 不读写 liaison 或客户授权表；不新增 OSS 上传、导入任务表、后端接口、OpenAPI、数据库迁移或权限。
- 不支持 `.xls`、`.csv`、多文件、跨工作表合并、公式求值或服务端解析。
- 不新增底部栏目或 GoRouter 顶层路由，不改变客户列表的现有分页、搜索和新建/会员动作。
- 不新增 PNG/备份/检查器/运维文件。

## Decisions

### D1 入口与页面：复用客户页，根 Navigator 覆盖层

- `FieldCustomerListPage` 增加可选 `onImportCustomers`；仅 `CustomerDirectoryRoute` 在 `isFounder` 为 true 时传入，和现有新建/会员动作同一判断。页眉动作为 `HeaderAction(glyph: PaperGlyph.list, label: '导入', semanticLabel: '导入客户', tooltip: '从 Excel 导入客户')`，不新增图标字形。
- 点击后用 `Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(...))` 打开导入路由。该路由位于 `FieldApp` 原有 `SessionGate` 之外，必须把 `SessionBoundRoute` 与 `SessionGate` 组合起来，而不是只包前者：
  ```dart
  MaterialPageRoute<void>(
    builder: (_) => SessionBoundRoute(
      controller: session,
      child: SessionGate(
        controller: session,
        child: CustomerImportPage(...),
      ),
    ),
  )
  ```
  `SessionGate` 保证退出/换账号后不渲染工作区或登录页残留；`SessionBoundRoute` 在会话身份变化时 pop 根路由，二者共同关闭导入页。生产入口要求 `dependencies.sessionController` 非空；为空时不打开导入页，保持客户列表（测试显式注入 controller）。不登记 `/customers/import`，因为 `FieldPageRouter.resolveCustomer` 会把 `/customers/:customerId` 的 `import` 解析成客户 id。这样不修改 `frontend--field-navigation`，返回仍回到原客户列表与滚动位置。
- `CustomerImportPage` 用 `FieldPageFrame(header: PageHeader(contextLabel: '导入客户', showBack: true))`；页内无底部栏目。首次打开后自动触发一次文件选择：**取消则 `Navigator.maybePop()` 回原客户列表**，不显示空态/错误。已有预览时点「重新选择」再取消：**保留原预览**，不关闭页面、不报错。已有预览时重新选择到非法文件/解码失败：保留原预览并显示附加错误，不清掉已打开内容。`_picking`/`_parsing` 防重入，取消不改变已有预览。
- `CustomerDirectoryRoute` 增加可选 `CustomerImportFilePicker? importFilePicker`、`CustomerExcelParser? importParser` 仅用于测试注入；生产用默认实现，不把解析器放进 `FieldPageDependencies`，避免扩大全局依赖面。

### D2 文件选择：官方 `file_selector`，扩展名 + MIME 双过滤

- 使用 [`file_selector` 1.1.0](https://pub.dev/packages/file_selector) 的 `openFile`，类型组为 `.xlsx` 扩展名加 `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet` MIME。官方平台矩阵包含 Android SDK 21+，Android 走系统 SAF/文件选择器，不需要存储权限；`extensions` 与 `mimeTypes` 在 Android 均支持（[官方 API](https://pub.dev/documentation/file_selector/latest/file_selector/openFile.html)、[XTypeGroup](https://pub.dev/documentation/file_selector/latest/file_selector/XTypeGroup-class.html)）。
- 不选 `file_picker`：其 Android 自定义扩展名过滤依赖 MIME/实现细节；`file_selector` 是 Flutter 官方联邦插件，权限面更小。也不选 `excel_community`：它虽更活跃，但会引入更大的依赖/维护面；本轮只需读取 `.xlsx`，`excel` 4.0.6 的 `Excel.decodeBytes` 足够。
- 选择后先读 `XFile.length()`，超过 5 MiB 或文件名不以 `.xlsx`（大小写不敏感）结尾时不读字节，直接显示可恢复错误。再 `readAsBytes()`，读后复核字节长度；文件名为空时用「所选文件」显示，不向日志写路径或内容。`pick()` 返回 `null` 表示取消：页面据“是否已有预览”决定首次取消弹回列表、重选取消保留预览；取消本身不产生错误。
- 选图端口模式复用到文件：`abstract interface class CustomerImportFilePicker` + `SystemCustomerImportFilePicker`；测试注入 fake，不触碰平台通道。平台异常（插件缺失、无可用文件应用、URI 读取失败、选择器已打开）映射为固定中文提示，不泄露路径/原始异常。

### D3 解码：`excel` 纯 Dart，空表是预览不是错误

- 使用 [`excel` 4.0.6](https://pub.dev/packages/excel) 的 `Excel.decodeBytes(List<int>)`；平台矩阵含 Android，无原生通道。该解码是同步的，页面通过 `Isolate.run` 调用顶层纯函数，避免大文件阻塞 UI；跨 isolate 只返回字符串/整数/布尔/列表组成的预览模型，不返回 `Excel`、`Sheet` 或 Flutter 对象。
- 只取工作簿第一个工作表（`excel.tables.keys.first`；没有表则 `noWorksheet`）。不调用 `getDefaultSheet`，避免“默认工作表”与第一个表在部分文件不一致；不合并多表。
- 遍历 `sheet.rows`，保留原始 1-based 行号；有效行定义为至少一个非空单元格。总行数为全部有效行数，总列数为出现过非空单元格的最大列索引 + 1。首行不假定为表头，列标签使用 A/B/C…（超过 Z 用 AA/AB…）；单元格按 `Data.value` 的 `CellValue` 子类型格式化：文本原样，数字/布尔用无业务语义的字符串，日期/时间用 `yyyy-MM-dd` / `HH:mm:ss`（日期时间加时分秒），公式显示 `=原文` 且不求值，空单元格留空。
- 预览最多 50 个有效行、64 列；超出只截断展示并返回 `truncatedRows`/`truncatedColumns`。**不因空工作表、任意首行、行数或列数拒绝文件**；只有 0 字节、非 `.xlsx`、超过 5 MiB、损坏/非工作簿 ZIP、无工作表、读取失败才是错误。5 MiB 是解码前的大小上限，50/64 是渲染上限；两者都不做客户字段/模板校验。
- 页面状态机：`idle -> picking -> parsing -> preview`；首次 picker 取消直接回列表，首次 picker/解码失败进入 `error`；已有预览后重选取消保持 `preview`，重选失败保持 `preview` 并显示附加错误。`preview` 和 `error` 都不提供提交/导入/下一步。关闭时丢弃字节与预览，不写缓存、日志、数据库或网络。
- 异步竞态：每次 picker/解析开始前递增页面 `_generation`，并记录打开页时的会话用户 id；picker 返回、isolate 返回、异常和 `maybePop` 都检查 `mounted && generation == _generation && owner == 当前会话用户 id`。页面 dispose、退出、换账号或用户取消时递增 generation；旧 picker 结果/旧解析结果不得 setState、不得显示预览、不得把上一账号文件带到新账号。`SessionBoundRoute` 负责关闭路由，`SessionGate` 负责不渲染旧工作区；页面内的 generation 负责异步结果不复活。
- 不引入 `CustomerInput`、`CustomerRepository` 或客户字段限制；预览模型与业务草稿完全分离，避免“看起来能导入”的假承诺。

### D4 呈现与可访问性

- 预览页顶部固定一块 `PaperCard` 说明「字段映射待确认，本轮不导入」，并显示文件名、工作表名、总行数、截断提示；下方为横向可滚动、纵向页内滚动的原始表格，行号与列字母固定可见。表格不使用 `DataTable` 的全量排序/选择能力，只渲染 50×64 上限。
- 页眉动作「重新选择」与「关闭」使用现有 `PaperButton`/`PaperIcon`；没有「导入」「下一步」「完成」按钮。读取中显示进度与禁用重复选择；失败显示原因和重新选择入口。首次取消直接回列表，不显示错误；已有预览后重选取消保留预览、不显示错误；重选失败在保留预览的同时显示附加错误。
- 不改变 `standard--frontend-visual-style`、`frontend--design-language` 或客户列表视觉；不新增图片资产。表格语义只读，错误文案可被读屏读取。
- 非创始人直接构造页面在测试中仍可渲染，但生产入口只在创始人页眉出现；页面本身不写数据，因此不存在越权写入。退出/换账号由 `SessionBoundRoute` + `SessionGate` 关闭并遮断页面，页面 generation 同时拒绝迟到 picker/解析结果，旧文件字节不跨账号显示。

### D5 依赖与文件边界

- `pubspec.yaml` 增加 `file_selector: ^1.1.0`、`excel: ^4.0.6`；本轮规划不改 `pubspec.lock`，实施阶段由 `flutter pub get` 更新。两者均为纯 Dart/官方插件，不引入 OSS、数据库或后端 SDK。
- 新增文件保持两个：`lib/field/features/customer/customer_import.dart`（模型、端口、默认 picker/parser、错误与格式化）和 `customer_import_page.dart`（页面/状态机）；只改 `field_customer_list_page.dart`、`customer_route_pages.dart`。测试集中在一个 `test/field/customers/customer_import_test.dart`，避免碎片化。
- 本轮无数据库事务、无写请求、无文件上传，列映射保持 TODO，页面不承诺成功。若后续确认写入，仅允许 `customer`、`customer_membership`、`membership` 三表；不得读写 liaison 或客户授权表。后续如何推进由用户确认，不强制新增工作流。

## Interface / Error Contract (IEC)

```dart
final class PickedCustomerImportFile {
  const PickedCustomerImportFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

abstract interface class CustomerImportFilePicker {
  Future<PickedCustomerImportFile?> pick();
}

enum CustomerImportFailureKind {
  unsupportedExtension,
  emptyFile,
  tooLarge,
  unreadable,
  corruptWorkbook,
  noWorksheet,
  readFailure,
}

final class CustomerImportException implements Exception {
  const CustomerImportException(this.kind, this.message);
  final CustomerImportFailureKind kind;
  final String message;
}

final class CustomerImportRow {
  const CustomerImportRow({required this.sheetRow, required this.cells});
  final int sheetRow; // 原始 1-based 行号
  final List<String?> cells; // 最多 64 列，保留空单元格
}

final class CustomerImportPreview {
  const CustomerImportPreview({
    required this.fileName,
    required this.sheetName,
    required this.rows,
    required this.totalRows,
    required this.totalColumns,
    required this.truncatedRows,
    required this.truncatedColumns,
  });
  final String fileName;
  final String sheetName;
  final List<CustomerImportRow> rows; // 最多 50 行
  final int totalRows;
  final int totalColumns;
  final bool truncatedRows;
  final bool truncatedColumns;
}

abstract interface class CustomerExcelParser {
  /// 只做结构与解码；不映射客户字段，不读写业务表。
  /// 失败抛出 [CustomerImportException]。
  Future<CustomerImportPreview> parse(
    PickedCustomerImportFile file, {
    int maxPreviewRows = 50,
    int maxPreviewColumns = 64,
  });
}
```

- `unsupportedExtension` 只在选择器返回非 `.xlsx` 文件名时出现；`emptyFile` 为 0 字节；`tooLarge` 为 >5 MiB；`unreadable` 为选择器/URI/读取异常；`corruptWorkbook` 为 ZIP/工作簿解码失败；`noWorksheet` 为解码成功但无工作表；`readFailure` 为其它读取异常。
- `pick()` 返回 null 是取消，不是错误：无预览时关闭导入页回客户列表；已有预览时保持预览和页面。
- 空工作表、首行为任意文字、0 行、超过 50 行/64 列都不是失败；预览模型以 `totalRows=0` 或截断提示表达。
- 会话组合固定为 `SessionBoundRoute(controller: session, child: SessionGate(controller: session, child: CustomerImportPage(...)))`；缺少 controller 不打开导入页。所有错误都是页面本地状态；不调用 `CustomerRepository`、不弹成功 SnackBar、不写任何存储。

## Scenario Mapping

| Spec scenario | Design decision | Planned test |
|---|---|---|
| 创始人选择有效文件 | D1, D2 | `customer_import_test.dart` 中的入口/选择测试 |
| 首次取消返回客户列表 | D1, D2 | 首次 picker 返回 null 后 `maybePop` |
| 重新选择取消保留原预览 | D1, D3 | 已有 preview 的取消分支 |
| 非 xlsx | D1, D2 | fake picker 非法扩展名 |
| 任意首行都只做原始预览 | D3, D4 | parser 任意首行/列标签测试 |
| 空工作表与预览上限 | D3, D4 | 0 行预览、51 行/65 列截断测试 |
| 空文件、损坏文件与无工作表 | D2, D3 | 0 字节/损坏 ZIP/无表测试 |
| 超限、失败与重新选择 | D2, D3 | >5 MiB 拒绝、重选失败保留旧预览、重选成功替换 |
| 选择中退出 | D1, D3 | gated picker + SessionBoundRoute/SessionGate |
| 解码中换账号 | D1, D3 | gated parser + generation/owner 竞态 |

## Risks / Trade-offs

- **依赖体积/版本**：`excel` 4.0.6 维护较旧，但其 `decodeBytes`/`rows` API 稳定、纯 Dart；`file_selector` 为官方插件。若实施时依赖解析冲突，先以 `flutter pub get` 结果为准，不回退到业务表写入。
- **内存**：5 MiB 上限不能完全阻止高压缩比文件在解码时膨胀；已在后台 isolate 解码、只保留 50×64 预览，且不缓存。若实测 OOM，可再评估流式解析或更小上限，不在本轮猜业务模板。
- **无映射的误解**：页面明确「字段映射待确认，本轮不导入」且没有提交按钮；但用户可能仍期待成功。关闭/重新选择不显示成功，避免虚假承诺。
- **将来写入边界**：未来映射/事务写入不在本设计内；保留 TODO，后续由用户确认如何推进。若写入，只允许三张客户/会员表，不能因本轮预览模型而顺手写 liaison/授权。
- **路由**：直接 `MaterialPageRoute` 不改导航规格；若未来要求深链或返回来源参数，再评估导航接线。
