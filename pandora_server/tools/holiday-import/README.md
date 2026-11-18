# holiday-cn 独立离线适配器

本目录只有一个实现文件 `HolidayCn.java`，把 NateScarlet/holiday-cn 的年度 JSON 转换为
`services/holiday` 的 `HolidayCalendarSourceData` 可直接映射的本地标准快照。它**不属于**
`pandora_server/src`，不参与服务端 Maven 构建，不提供 Service/Controller，也不会被应用启动
或查询路径调用。

- 来源仓库：<https://github.com/NateScarlet/holiday-cn>
- 来源许可：MIT
- 抓取 URL（仅 `fetch` 命令使用）：
  `https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json`
- 运行环境：JDK 17，无第三方依赖，无 `pom.xml`

## 实际 JSON 结构（已核验）

核验日期 2026-11-06。2026、2027 年文件，以及跨年的 2023、2024 年文件采用同一结构：

```json
{
  "$schema": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/schema.json",
  "$id": "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/2026.json",
  "year": 2026,
  "papers": ["https://www.gov.cn/zhengce/zhengceku/202511/content_7047091.htm"],
  "days": [
    {"name": "元旦", "date": "2026-01-01", "isOffDay": true},
    {"name": "元旦", "date": "2026-01-04", "isOffDay": false}
  ]
}
```

观察到的关键事实：

- `year` 是**国务院公告标题年**，不是每个日期的日历年。例如实际 `2023.json` 含
  `2022-12-31` 的元旦假期；`2019.json` 含 `2018-12-29` 至 `2018-12-31`。
- 数据只列公告休息日和补班日，**与假期连休的普通周末不列出**。例如 2026-01-10
  是普通周六，不在 2026 数据中；服务端必须在 `coverage` 内按星期六/星期日补齐。
- `papers` 是国务院公告链接；适配器只接受 `gov.cn` 的 HTTP(S) URL。
- 2026 年实际文件有 39 行，2027 年 34 行。未来年度可能尚未发布；404、空数组或缺失文件
  都不表示“没有假日”。

## 快照格式

无冲突时输出四个顶层字段，名称与 `HolidayCalendarSourceData` 的字段语义一一对应；
保留冲突时额外输出 `conflicts` 证据数组，冲突日期不进入 `entries`：

```json
{
  "version": "holiday-cn-2026-2026-1505f49af253e76b",
  "verifiedAt": "2026-11-06T12:00:00Z",
  "coverage": {
    "startInclusive": "2026-01-01",
    "endExclusive": "2027-01-01"
  },
  "entries": [
    {"date": "2026-10-01", "type": "HOLIDAY_REST", "name": "国庆节"},
    {"date": "2026-10-10", "type": "MAKEUP_WORK", "name": "国庆节"}
  ]
}
```

当前公共模块的真实枚举名是 `HOLIDAY_REST`、`MAKEUP_WORK`、`REGULAR_WORK`、
`WEEKEND_REST`。本适配器只输出前两个；普通日不写入 `entries`。

显式部分覆盖时 `coverage.endExclusive` 会是 `2027-12-01`，表示
`[start, 2027-12-01)`；2027-12-01 及以后不在快照内，必须由 loader 返回未知：

```json
{
  "version": "holiday-cn-2027-2027-...",
  "verifiedAt": "2027-11-30T12:00:00Z",
  "coverage": {
    "startInclusive": "2027-01-01",
    "endExclusive": "2027-12-01"
  },
  "entries": [
    {"date": "2027-01-01", "type": "HOLIDAY_REST", "name": "元旦"}
  ]
}
```

字段映射：

| 标准 JSON | 目标 |
| --- | --- |
| `version` | `HolidayCalendarSourceData.version` |
| `verifiedAt` | `HolidayCalendarSourceData.observedAt`（已核验时间） |
| `coverage.startInclusive/endExclusive` | `HolidayCalendarCoverage` |
| `entries[].date/type/name` | `HolidayCalendarEntry` |

本地 loader 按字段名读取快照；导入工具不参与服务端运行时。

### verifiedAt 契约

- 顶层必填，ISO-8601 UTC 字符串；输出统一规范化为 `Z` 结尾的 `Instant.toString()`。
- 接受 `2026-11-06T12:00:00Z`、`2026-11-06T12:00:00+00:00`；拒绝无时区、日期-only、
  非 UTC 偏移（如 `+08:00`）和空值。
- 这是**整组输入文件的真实核验时间**：审核人对照公告完成核验后，通过 CLI 明确传入。
  它不是抓取时间、文件 mtime 或命令执行时间，工具不能也不应从来源 JSON 推断。
- `convert` 没有系统时钟参数，也不读取当前时间；不会因为重新转换或服务启动自动把旧文件
  的 `verifiedAt` 刷新成现在。没有重新核验就不得改这个时间。
- `version` 由年度文件内容、目标范围和覆盖模式决定；`verifiedAt` 是独立的新鲜度/核验声明，
  不参与内容版本。
- CLI 缺失 `--verified-at` 或格式非法时拒绝生成并返回 64。

## 覆盖规则：完整年与显式部分年

目标年 `Y` 的**完整**覆盖是 `[Y-01-01, (Y+1)-01-01)`；为了证明 `Y` 年 12 月不受下一年度
公告影响，完整模式要求并读取：

| 文件 | 用途 |
| --- | --- |
| `fromYear.json` ... `toYear.json` | 每个公告年的休息日/补班日 |
| `toYear+1.json` | 核验 `toYear` 年 12 月的跨年日期 |

- `Y+1` 的年报可能含 `Y` 年 12 月日期（如 2023 对 2022 年 12 月）；这些日期会合并到
  目标快照，`Y+1` 自身年度的日期不会泄漏进来。
- 缺少 `Y+1`、HTTP 404、`days` 为空、`year` 与文件名不符、没有休息日、日期超出
  `[Y-1-12-01, Y-12-31]`、重复日期、非 gov.cn 公告、跨公告年同日期分类冲突，都会失败。
- 完全一致的跨文件重复保留一条；分类或名称不同立即失败，不静默选择。
- 目标范围最多 50 年；`coverage` 最多约 50 年，避免坏数据撑爆内存。

**显式部分覆盖**（`--partial-through-december-1`）用于下一年度公告尚不存在、但已核验
当前年 `Y` 文件的情况：

- 只读取 `fromYear.json` ... `toYear.json`，不要求、也不读取 `toYear+1.json`。
- `coverage` 固定为 `[起始日, toYear-12-01)`。2027 年场景下，2027-01 至 2027-11 可用；
  2027-12-01 及以后必须未知。
- 即使目录里存在 `2028.json`，部分模式也不会读取它或自动扩展覆盖。空文件不能冒充
  “已核验的下一年度文件”。需要完整 2027 时必须另用完整模式并提供有效的 2028。
- 目标年以前各年仍由目标范围内下一年度文件支撑；例如 `2026..2027` 部分模式读取
  2026、2027，2026 全年可用，2027 只到 11 月底。
- **2027 完整年当前不可生成**：需要 2028 公告文件。2027 的部分覆盖必须明确选择，
  不能把未证明的 12 月自动写成已知。

## 构建、运行、测试

在 `pandora_server/tools/holiday-import/` 下执行：

```powershell
javac -encoding UTF-8 HolidayCn.java HolidayCnTest.java
java HolidayCnTest

# 离线导入环境：只在这里联网抓原始年度文件
java HolidayCn fetch --from-year 2026 --to-year 2027 --out-dir raw

# 纯本地转换；完整目标年 2026 还需要 raw/2027.json。
# verified-at 是实际核验时间，不是执行命令的时间。
java HolidayCn convert --input-dir raw --from-year 2026 --to-year 2026 `
  --verified-at 2026-11-06T12:00:00Z --preserve-conflicts --out holiday-cn-2026.json

# 2027 公告已核验、2028 尚不存在时的显式部分覆盖：
# 只读取 raw/2027.json，coverage 截止 [2027-01-01, 2027-12-01)，12 月及以后未知。
java HolidayCn convert --input-dir raw --from-year 2027 --to-year 2027 `
  --verified-at 2027-11-30T12:00:00Z --partial-through-december-1 `
  --preserve-conflicts --out holiday-cn-2027-partial.json
```

`fetch` 使用固定来源 URL，不接收任意 URL；`convert` 只读本地文件，不联网。输出不写时
打印到 stdout。已存在输出默认拒绝覆盖，显式传 `--force` 才覆盖。`--verified-at` 缺失或
非法时不会生成任何文件。部分覆盖必须显式传 `--partial-through-december-1`；此模式即使
看到 `2028.json` 也不会读取或用它补 12 月。`convert` 默认保留跨公告年冲突证据
（`conflicts`），冲突日期不进入 `entries`，由查询层返回 `UNKNOWN`；需要旧的整份失败
行为时显式传 `--strict-conflicts`。

`HolidayCnTest` 不访问网络，测试内容包括：

- 实际结构样本的 2026 转换、国庆/补班类型；
- 2023 公告年包含 2022-12-31 的跨年处理；
- 缺少下一年度文件、404、空 `days`、年份不符、日期越界、重复日期、非 gov.cn 公告；
- 跨公告年冲突；
- 普通周末省略；
- `verifiedAt` 显式保留（旧时间不会被当前时间替换），以及缺失/非法/非 UTC 时间拒绝；
- 2027 部分覆盖只到 `2027-12-01`（不含），12 月来源行不进入 entries，12 月查询未知；
- 部分模式不读取/不使用空的下一年度文件；完整模式遇到空的下一年度文件必须失败；
- 输出字段和当前 `HolidayCalendarSourceData` 的枚举名/结构互通。

本次执行结果：`ALL TESTS PASSED: 53 checks`。

## 人工审核步骤（本工具不自动发布）

本工具不包含审批字段或审批命令；审核是离线发布流程的人工步骤：

1. 在离线导入环境取得原始 JSON，记录文件 SHA-256。若 `fetch` 不可用，可以用浏览器或
   可信镜像取得同内容文件，命名为 `<year>.json`。
2. 逐个打开 `papers` 中的国务院公告，确认标题年份、文号和发布机关与输入年度一致。
3. 人工比对每个放假区间和每个补班/调休日；重点检查跨年 12 月日期，以及目标年 12 月
   是否已被下一年度文件核验。
4. 接受“与假期连休的普通周末不列出”的语义：未列入的周末由本地 loader 判为普通周末，
   不能当成公告休息日，也不能因为来源省略就报错。
5. 明确选择覆盖模式：完整年必须有已核验的 `Y+1`；若下一年度公告不存在，只能显式选择
   `--partial-through-december-1`，接受 12 月及以后未知。
6. 检查输出 `coverage` 的起止边界；部分模式终点必须是 `12-01`（不含）。不得手工改成
   12-31，也不得用空的 `Y+1.json` 冒充完整年。
7. 把**本次实际完成核验的时间**填入 `--verified-at` 再生成输出；不得用命令执行时间或
   服务启动时间。没有重新核验时，保留原 `verifiedAt` 或不要发布新文件。
8. 审核通过后，才把 JSON（或由其映射的 `HolidayCalendarSourceData`）交给本地 loader，
   放到服务端只读的本地快照位置。服务端运行时不得调用本目录的 `fetch`。
9. 来源年度更新时重新执行 1–8；未通过审核前保留旧快照，或让相关日期返回未知。

自动结构校验不能证明公告语义完整；最后一步必须由人对照国务院公告完成。

## 网络边界

- 唯一网络代码是 `HolidayCn.fetch`；`convert`、`toJson`、模型和本地校验均无网络调用。
- 文件位于 `tools/`，不进入 `pandora_server/src`，不进入 Spring 运行时类路径。
- 不要把本文件复制到 `services/holiday` 的加载路径，不要让 `HolidayCalendarSource.load()`
  调用 `fetch`。服务端只读取已审核的本地快照。

## 已知限制

- 仅支持中国大陆国务院统一安排，不处理地方性/单位自行调整。
- 只映射公告休息日和补班日，不代表逐日法定计薪假日。
- 普通周末规则固定为周六/周日；未来若公共模块支持其他规则，应同步修改。
- `version` 由年度文件 SHA-256、目标范围和覆盖模式决定；`verifiedAt` 是独立显式声明，
  不由本工具用系统时间推断或刷新。
- 部分覆盖的终点固定为 `Y-12-01`，不是任意可配置日期；完整 12 月仍必须由 `Y+1` 支撑。
