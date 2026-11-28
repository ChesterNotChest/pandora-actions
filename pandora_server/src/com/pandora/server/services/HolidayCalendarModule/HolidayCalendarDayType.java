package com.pandora.server.services.HolidayCalendarModule;


/**
 * 节假日日历中的有效日类型，与公告语义对齐。
 *
 * <p>类型描述的是这一天实际是上班还是休息，不是“这一天是不是法定节假日”。
 * 例如国庆假期中的周末标为 {@link #HOLIDAY_REST}，调休上班的周六标为
 * {@link #MAKEUP_WORK}。前两项描述放假安排，不等同逐日法定计薪假日。
 */
public enum HolidayCalendarDayType {

    /** 公告安排的休息日，可以落在工作日或周末。 */
    HOLIDAY_REST,

    /** 公告补班日/调休上班日，通常是周末，但这里不硬编码星期。 */
    MAKEUP_WORK,

    /** 普通工作日：周一至周五，且不是节假日、也不是补班日。 */
    REGULAR_WORK,

    /** 普通周末：周六或周日，且不是节假日安排的一部分。 */
    WEEKEND_REST;

    public boolean isWorkday() {
        return this == REGULAR_WORK || this == MAKEUP_WORK;
    }

    public boolean isRestDay() {
        return !isWorkday();
    }
}
