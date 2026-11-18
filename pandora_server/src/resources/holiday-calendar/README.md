# 节假日本地基线快照

本目录的快照用于服务启动时的立即可用数据、开发/测试环境和离线回放。生产开启
`pandora.holiday.remote.enabled=true` 后，后端会从两个第三方来源自动抓取并定时
替换：holiday-cn 为主源，holiday-calendar 的 npm `@latest` 为备选源（每个年度
JSON 仍严格校验）。查询路径不访问网络；后台刷新失败时保留上一份成功快照
（启动时即本目录快照）。

## 主来源：holiday-cn

`snapshot.json` 由 NateScarlet/holiday-cn 的 2026、2027 公告年度数据生成。原项目
许可见同目录 `HOLIDAY-CN-LICENSE.txt`。数据按公告标题年组织，可能包含前一年 12 月
日期；后端适配器在同一日期出现于多个年度文件时采用较新年度文件。

2026 年公告日期及放假／补班类型 39 项、2027 年 34 项均已逐项与国务院公告核对，
核验时间为 2026-11-06 08:35:36 UTC。快照覆盖 `[2026-01-01, 2027-12-01)`；2028 年
公告当时未发布，2027 年 12 月及以后不在该基线快照的可信覆盖内。

- 2026 源文件 SHA-256：`0dcfd8004351e132ce15e8444de4df123265b3f490f7e2f8346631122cb5b709`
- 2027 源文件 SHA-256：`1dec7120abb4c328cc88bf596ac5ef448b5d674c1840fa244b2da4a303c1bb9d`
- 快照 SHA-256：`5c6b16aef6c8f3cefb0a0bf5fa558dd0655fbb3415e8388b491b79bbb6c43a35`

运行时更新不再依赖人工运行工具；`snapshot.json` 被保留为启动基线和离线兜底。
生产抓取地址、年度范围和超时由 `pandora.holiday.remote.*` 配置。

## 备选来源：holiday-calendar

`fallback-snapshot.json` 是启动基线，由 npm 包 `holiday-calendar@1.5.0` 的 CN
2026/2027 年度数据转换；运行时远程来源跟随 `@latest`，不锁死该版本。包元数据声明
MIT 许可，全文见同目录 `HOLIDAY-CALENDAR-LICENSE.txt`。基线的来源：

- https://unpkg.com/holiday-calendar@1.5.0/data/CN/2026.json
- https://unpkg.com/holiday-calendar@1.5.0/data/CN/2027.json
- npm 包版本 `1.5.0`，registry `gitHead` `f1df4fd27767202eb2cf24ca32c8dec534a64159`

该备选源同样逐项与国务院公告核对：

- [国务院办公厅关于 2026 年部分节假日安排的通知](https://www.gov.cn/zhengce/content/202511/content_7047090.htm)
- [国务院办公厅关于 2027 年部分节假日安排的通知](https://www.gov.cn/zhengce/content/202611/content_7085101.htm)

2026 年 39 项、2027 年 34 项，共 73 项；日期及 `HOLIDAY_REST`/`MAKEUP_WORK` 类型与
主快照完全一致，名称保留源数据的 `name_cn`。核验时间为 2026-11-06 09:21:39 UTC，
覆盖 `[2026-01-01, 2027-12-01)`。

- 2026 源文件 SHA-256：`5293761984A3702ECF9766057D56AB77B5B1DE02699C1CDE3C93A765C4886903`
- 2027 源文件 SHA-256：`2ECDD11C79B432EC03560FEE931665B61814A2C6B1E4BAD276ABCF928187E5E0`
- 合并源 SHA-256：`f57b991e604ba5e29d39c80d219ae6b38b575e905e5b3a31fa0b58189ff14036`
- 快照版本：`holiday-calendar-1.5.0-2026-2027-f57b991e604ba5e2`
- 快照 SHA-256：`1520715d26d020ae55124d34af27996177e4083eff40820f7bc46e9ae33176d8`

## 自动更新边界

- 默认关闭；生产 `application-prod.yml` 开启。开发和测试使用本地快照，测试通过
  注入的 HTTP 替身验证自动抓取。
- 每轮后台刷新从各来源最早记录年份请求到业务时区当前年份，跨年时重新计算年度
  窗口，不设固定 50 年上限；holiday-cn 额外探测下一年度作为跨年完整性信号，404
  时安全截止到当前年 12-01（不含）。
- 连接/读取超时和响应大小有上限；不按查询日期发请求，打开日历不会触发抓取。
- 主源失败保留上一份成功快照，仍不可用时按日期使用备选源；两者都不可用时返回
  UNKNOWN 并记录错误。
- 两个来源各自解析自己的年度 JSON，只通过 `HolidayCalendarSource` 统一接入；
  holiday-calendar 运行时跟随 npm `@latest` 并保持严格字段校验。
