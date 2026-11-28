/**
 * 中国法定节假日/调休工作日公共模块。
 *
 * <p>本包不提供 HTTP controller，也不依赖数据库。来源由
 * {@link com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource} 注入；可以是
 * 启动用本地快照，也可以是按年度自动抓取的第三方适配器。未注入来源时所有查询
 * 返回 UNKNOWN。只有来源明确声明覆盖区间并通过校验的不可变快照，才允许在区间内
 * 按星期补齐普通工作日/周末。
 *
 * <p>远程适配器只在后台刷新时通过 {@link com.pandora.server.services.HolidayCalendarModule.HolidayHttpTransport}
 * 发起有界请求；查询路径不触发网络。
 */
package com.pandora.server.services.HolidayCalendarModule;

