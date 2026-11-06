# holiday-calendar 独立离线适配器

本目录的 `HolidayCalendar.java` 是第二个第三方来源适配器，独立把
`holiday-calendar@1.5.0` 的中国大陆年度 JSON 转成现有统一快照：

```text
version / verifiedAt / coverage / entries
```

它不修改、不依赖 `services/holiday` 领域代码，不属于服务端 Maven 源码集，不提供
Controller/Service。只有 `fetch` 命令访问公网；服务端启动、查询和快照读取不得调用本类。

- 来源包：`holiday-calendar@1.5.0`（固定版本，不跟随 latest）
- npm 包：<https://www.npmjs.com/package/holiday-calendar>
- 仓库：<https://github.com/cg-zhou/holiday-calendar>
- 许可：MIT
- 抓取 URL（仅 `fetch` 使用）：
  `https://unpkg.com/holiday-calendar@1.5.0/data/CN/{year}.json`
- 运行环境：JDK 17，无第三方依赖，无 pom

## 实际 JSON 结构（已核验）

`HolidayCalendarTest` 使用的 2026/2027 文件就是 unpkg 1.5.0 的实际文件，SHA-256 与随服务
快照 README 一致：

- 2026：`5293761984A3702ECF9766057D56AB77B5B1DE02699C1CDE3C93A765C4886903`
- 2027：`2ECDD11C79B432EC03560FEE931665B61814A2C6B1E4BAD276ABCF928187E5E0`

```json
{
  "year": 2026,
  "region": "CN",
  "dates": [
    {
      "date": "2026-01-01",
      "name": "元旦",
      "name_cn": "元旦",
      "name_en": "New Year's Day",
      "type": "public_holiday"
    },
    {
      "date": "2026-01-04",
      "name": "元旦补班",
      "name_cn": "元旦补班",
      "name_en": "New Year's Day Workday",
      "type": "transfer_workday"
    }
  ]
}
```

映射：

- `public_holiday` → `HOLIDAY_REST`
- `transfer_workday` → `MAKEUP_WORK`
- 快照名称取 `name_cn`
- 普通周末不出现在 `entries`，由 loader 在 `coverage` 内按周六/周日补齐

## 跨年、覆盖与 verifiedAt

### 跨年

holiday-calendar 的数据按**日历年**组织：`2026.json` 只描述 2026 年，`2027.json` 只描述
2027 年。适配器严格拒绝任何不属于 JSON `year` 的日期，例如 2026 文件中的 2027-01-01
直接失败；不会像公告标题年来源那样合并上一年 12 月日期。

### 覆盖模式

- **默认完整年**：目标范围 `fromYear..toYear` 需要 `fromYear.json` 到 `toYear+1.json`。
  `Y+1` 是“下一年度数据已存在”的完整性信号；不把它的日期并入目标年。
  `coverage = [fromYear-01-01, (toYear+1)-01-01)`。
- **显式部分覆盖**：CLI 加 `--partial-through-december-1`，只读取
  `fromYear.json .. toYear.json`，不要求、也不读取 `toYear+1.json`。
  `coverage = [fromYear-01-01, toYear-12-01)`；12 月及以后未知。
  即使目录中存在 Y+1，部分模式也不会读取它。
- 部分模式中，若来源 Y 文件包含 12 月日期，日期会因不在覆盖区间而被排除；不能把未证明的
  12 月标为已知。
- 空 Y+1 文件不能冒充完整年：完整模式必须通过非空、合法解析；部分模式不依赖 Y+1。

### verifiedAt

- 顶层必填，ISO-8601 UTC；接受 `Z` 或 `+00:00`，输出规范化为 `Z`。
- 必须由操作者显式传入 `--verified-at`，表示整组输入完成人工核验的真实时间；不得用
  `convert` 执行时间、下载时间或服务启动时间代替。
- 代码中没有系统时钟读取/自动刷新路径。没有重新核验不得推进该时间。
- 缺失、日期-only、无时区或非 UTC 偏移时拒绝生成并返回 64。

### version

- 格式：`holiday-calendar-1.5.0-<from>-<to>-<mergeHash16>`。
- `mergeHash16` 是**已加载原始年度文件按年份升序直接拼接后**的 SHA-256 前 16 位。
- 2026+2027 的合并 SHA-256 为
  `f57b991e604ba5e29d39c80d219ae6b38b575e905e5b3a31fa0b58189ff14036`，因此现有备选快照
  版本为 `holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2`。
- `verifiedAt` 不参与 version。

## 统一输出契约

```json
{
  "version": "holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2",
  "verifiedAt": "2026-11-06T09:21:39Z",
  "coverage": {
    "startInclusive": "2026-01-01",
    "endExclusive": "2027-12-01"
  },
  "entries": [
    { "date": "2026-01-01", "type": "HOLIDAY_REST", "name": "元旦" },
    { "date": "2026-01-04", "type": "MAKEUP_WORK", "name": "元旦补班" }
  ]
}
```

字段语义与 `HolidayCalendarSourceData` 相同；父代理按字段名接入，不修改本工具。

## 严格拒绝

- 缺失年度文件、HTTP 404、空文件、空 `dates`；
- `year` 与文件/请求年度不符；
- `region` 不是 `CN`；
- 未知 `type`、空名称、未知字段；
- 同一文件重复日期、跨文件重复日期；
- 日期不在 JSON 自己的 `year`（跨年/越界）；
- 完整模式缺少 Y+1 或 Y+1 为空/非法；
- 缺失或非法 `--verified-at`。

## 构建、运行、测试

在 `pandora_server/tools/holiday-import/` 下执行：

```powershell
javac -Xlint:all -encoding UTF-8 HolidayCalendar.java HolidayCalendarTest.java
java -Dfile.encoding=UTF-8 HolidayCalendarTest
```

### 生成与现有 fallback 完全一致的快照

`fixtures/holiday-calendar/2026.json`、`2027.json` 是上面的实际源文件。执行：

```powershell
java HolidayCalendar convert --input-dir fixtures/holiday-calendar `
  --from-year 2026 --to-year 2027 `
  --verified-at 2026-11-06T09:21:39Z `
  --partial-through-december-1 `
  --out fallback-generated.json
```

输出应与本地 `pandora_server/src/resources/holiday-calendar/fallback-snapshot.json`
逐字节一致：

- 版本：`holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2`
- 覆盖：`[2026-01-01, 2027-12-01)`
- 条目：73 条
- JSON SHA-256：`1520715d26d020ae55124d34af27996177e4083eff40820f7bc46e9ae33176d8`

### 联网抓取（仅离线导入环境）

```powershell
java HolidayCalendar fetch --from-year 2026 --to-year 2027 --out-dir raw
```

固定 URL、固定包版本；404 明确失败，不把未发布年度当作无假日。`convert` 不再联网。

### 测试结果

`HolidayCalendarTest` 不访问网络，覆盖实际源文件哈希、回放 fallback、完整/部分覆盖、
跨年拒绝、缺失、重复、越界、region/type、verifiedAt、404。当前结果：

```text
ALL TESTS PASSED: 38 checks
```

## 人工审核步骤（本工具不自动发布）

1. 固定使用 `holiday-calendar@1.5.0`；记录两个年度文件 SHA-256。不要用未固定的 latest。
2. 对照国务院公告逐项核对 2026/2027 的日期、`HOLIDAY_REST`/`MAKEUP_WORK` 和名称：
   - 2026：<https://www.gov.cn/zhengce/content/202511/content_7047090.htm>
   - 2027：<https://www.gov.cn/zhengce/content/202611/content_7085101.htm>
3. 明确覆盖模式：2028 公告不存在时只能使用 `--partial-through-december-1`，接受
   2027-12-01 及以后未知；完整 2027 必须有有效 2028 文件。
4. 检查输出 `coverage` 起止，确认边界外为未知；不得把 `endExclusive` 手工改成 12-31。
5. 使用实际核验时间填写 `--verified-at`；没有重新核验不得刷新。
6. 审核通过后才把快照交给本地 loader；服务端运行时不得调用 `fetch`。

## 来源与许可

数据来自 `holiday-calendar@1.5.0`，包元数据声明 MIT，完整许可文本见
`fixtures/holiday-calendar/LICENSE`。测试 fixtures 仅用于离线回归，保留来源文件名和上述归属；
使用时请一并遵守上游 MIT 许可。
