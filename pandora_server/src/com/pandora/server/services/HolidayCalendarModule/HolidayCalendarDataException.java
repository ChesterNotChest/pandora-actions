package com.pandora.server.services.HolidayCalendarModule;


/**
 * 来源数据非法：覆盖区间为空、条目重复/越界、类型与星期矛盾、节假日缺名称等。
 *
 * <p>非法数据只会使整份快照被拒绝；服务不会用其中一部分数据继续作答。
 */
public class HolidayCalendarDataException extends RuntimeException {

    public HolidayCalendarDataException(String message) {
        super(message);
    }

    public HolidayCalendarDataException(String message, Throwable cause) {
        super(message, cause);
    }
}
