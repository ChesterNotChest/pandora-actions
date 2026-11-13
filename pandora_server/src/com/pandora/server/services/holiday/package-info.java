/**
 * 中国法定节假日/调休工作日公共模块。
 *
 * <p>本包不访问网络，不提供 HTTP controller，也不依赖数据库。来源由
 * {@link com.pandora.server.services.holiday.HolidayCalendarSource} 注入；
 * 未注入来源时所有查询返回 UNKNOWN。只有来源明确声明覆盖区间并通过校验的
 * 不可变快照，才允许在区间内按星期补齐普通工作日/周末。
 */
package com.pandora.server.services.holiday;
