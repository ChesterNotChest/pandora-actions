# 节假日来源测试资源

本目录保留后端远程适配器测试所需的第三方原始年度 JSON，不参与生产运行时。

## holiday-calendar

- 测试样本：`holiday-calendar`（CN）；生产适配器运行时跟随 `@latest`，样本只用于离线回归。
- 来源 URL：
  - `https://unpkg.com/holiday-calendar@1.5.0/data/CN/2026.json`
  - `https://unpkg.com/holiday-calendar@1.5.0/data/CN/2027.json`
- 许可：MIT，全文见同目录 `LICENSE`
- 用途：验证年度 JSON 解析、类型映射、完整年度覆盖和上一年 12 月跨年日期；测试使用注入的 HTTP 替身，不访问外网。
- 2026/2027 为 `@1.5.0` 实际文件，SHA-256：
  - 2026：`5293761984A3702ECF9766057D56AB77B5B1DE02699C1CDE3C93A765C4886903`
  - 2027：`2ECDD11C79B432EC03560FEE931665B61814A2C6B1E4BAD276ABCF928187E5E0`
- 2000/2001/2019/2023 为最小回归 fixture，保留用户对 registry `@latest` 实查到的真实跨年日期：
  - 2000：1999-12-31；
  - 2001：2000-12-30/31；
  - 2019：2018-12-29/30/31；
  - 2023：2022-12-31。

holiday-cn 的许可见 `pandora_server/src/resources/holiday-calendar/HOLIDAY-CN-LICENSE.txt`。
