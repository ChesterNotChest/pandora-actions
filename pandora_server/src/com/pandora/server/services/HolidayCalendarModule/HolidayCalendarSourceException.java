package com.pandora.server.services.HolidayCalendarModule;


/**
 * 来源不可用：本地文件缺失、读取失败、网络超时或传输失败等。
 *
 * <p>该异常只表达“没有拿到数据”，不表达“某一天是工作日还是休息日”。
 */
public class HolidayCalendarSourceException extends RuntimeException {

    public HolidayCalendarSourceException(String message) {
        super(message);
    }

    public HolidayCalendarSourceException(String message, Throwable cause) {
        super(message, cause);
    }
}
