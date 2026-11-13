# 随服务分发的节假日快照

## 主来源：holiday-cn

`snapshot.json` 由 `tools/holiday-import/HolidayCn.java` 转换 [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn) 的 2026、2027 公告年度数据生成。原项目许可见同目录 `HOLIDAY-CN-LICENSE.txt`。

2026 年公告日期及放假／补班类型 39 项、2027 年 34 项均已逐项与国务院公告核对，核验时间为 2026-11-06 08:35:36 UTC。快照覆盖 `[2026-01-01, 2027-12-01)`；2028 年公告未发布，2027 年 12 月及以后不在可信覆盖内。

- 2026 源文件 SHA-256：`0dcfd8004351e132ce15e8444de4df123265b3f490f7e2f8346631122cb5b709`
- 2027 源文件 SHA-256：`1dec7120abb4c328cc88bf596ac5ef448b5d674c1840fa244b2da4a303c1bb9d`
- 快照 SHA-256：`5c6b16aef6c8f3cefb0a0bf5fa558dd0655fbb3415e8388b491b79bbb6c43a35`

服务端只读取本地快照；更新时应重新获取并核对公告，使用真实核验时间生成新快照。不能因为重新转换或重启而刷新核验时间。

## 备选来源：holiday-calendar

`fallback-snapshot.json` 由 npm 包 `holiday-calendar@1.5.0` 的 CN 2026/2027 年度数据转换。包元数据声明 MIT 许可（`package.json`），许可全文见同目录 `HOLIDAY-CALENDAR-LICENSE.txt`。来源：

- https://unpkg.com/holiday-calendar@1.5.0/data/CN/2026.json
- https://unpkg.com/holiday-calendar@1.5.0/data/CN/2027.json
- npm 包版本 `1.5.0`，registry `gitHead` `f1df4fd27767202eb2cf24ca32c8dec534a64159`

该备选源同样逐项与国务院公告核对：

- [国务院办公厅关于 2026 年部分节假日安排的通知](https://www.gov.cn/zhengce/content/202511/content_7047090.htm)
- [国务院办公厅关于 2027 年部分节假日安排的通知](https://www.gov.cn/zhengce/content/202611/content_7085101.htm)

2026 年 39 项、2027 年 34 项，共 73 项；日期及 `HOLIDAY_REST`/`MAKEUP_WORK` 类型与主快照完全一致，名称保留源数据的 `name_cn`。核验时间为 2026-11-06 09:21:39 UTC，覆盖 `[2026-01-01, 2027-12-01)`。备选源只在主源不可用、数据非法、快照过期或**明确不覆盖该日期**时按日期启用；不会把备选覆盖区间外的日期推成普通日，也不会因主源整体可用就拒绝备选覆盖的主源空缺日期。

- 2026 源文件 SHA-256：`5293761984A3702ECF9766057D56AB77B5B1DE02699C1CDE3C93A765C4886903`
- 2027 源文件 SHA-256：`2ECDD11C79B432EC03560FEE931665B61814A2C6B1E4BAD276ABCF928187E5E0`
- 合并源 SHA-256：`f57b991e604ba5e29d39c80d219ae6b38b575e905e5b3a31fa0b58189ff14036`
- 快照版本：`holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2`
- 快照 SHA-256：`1520715d26d020ae55124d34af27996177e4083eff40820f7bc46e9ae33176d8`

运行时只读取本地 classpath（或显式挂载文件）中的这两份快照，不访问上述 URL；公网抓取只属于离线导入/核验流程。主备选择按日期进行：同一范围可混合主源、备选源和 UNKNOWN。降级、刷新失败、快照保全或恢复会写入服务端日志；只有实际由备选回答的日期段才产生后端检修诊断。快照路径可分别通过 `pandora.holiday.snapshot` 与 `pandora.holiday.fallback-snapshot` 覆盖，但只允许本地 classpath/文件。
