package com.pandora.server.services.HolidayCalendarModule;


import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/**
 * 后端自动抓取的年度窗口：来源最早记录年份到业务时区的当前日期所在年份。
 *
 * <p>窗口不设人为的固定年数上限；每次刷新都根据注入的业务日期重新计算，因此
 * 跨年后会自动增加新年度。holiday-cn 额外请求下一年度文件作为跨年完整性探测，
 * 是否请求由适配器根据已公布情况（404）处理。
 */
public final class HolidaySourceYears {

    private HolidaySourceYears() {
    }

    public static List<Integer> resolve(int earliestYear, LocalDate currentDate) {
        Objects.requireNonNull(currentDate, "currentDate");
        if (earliestYear <= 0) {
            throw new IllegalArgumentException("节假日来源最早年份必须为正: " + earliestYear);
        }
        int currentYear = currentDate.getYear();
        if (currentYear <= 0) {
            throw new IllegalArgumentException("当前业务年份必须为正: " + currentYear);
        }
        if (earliestYear > currentYear) {
            throw new IllegalArgumentException(
                    "节假日来源最早年份不能晚于当前年份: " + earliestYear + " > " + currentYear);
        }
        int count = currentYear - earliestYear + 1;
        List<Integer> years = new ArrayList<>(count);
        for (int year = earliestYear; year <= currentYear; year++) {
            years.add(year);
        }
        return List.copyOf(years);
    }
}
