package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

/** 年度来源 JSON 的最小合法样本，测试不访问真实外网。 */
final class HolidaySourceTestData {

    private HolidaySourceTestData() {
    }

    static String holidayCn(int year, String... days) {
        return "{\"year\":" + year
                + ",\"papers\":[\"https://www.gov.cn/test-" + year + ".htm\"]"
                + ",\"days\":[" + String.join(",", days) + "]}";
    }

    static String cnDay(String date, String name, boolean offDay) {
        return "{\"name\":\"" + name + "\",\"date\":\"" + date
                + "\",\"isOffDay\":" + offDay + "}";
    }

    static String holidayCalendar(int year, String... dates) {
        return "{\"year\":" + year + ",\"region\":\"CN\",\"dates\":["
                + String.join(",", dates) + "]}";
    }

    static String calendarDate(String date, String name, String type) {
        return "{\"date\":\"" + date + "\",\"name\":\"" + name
                + "\",\"name_cn\":\"" + name + "\",\"name_en\":\"" + name
                + "\",\"type\":\"" + type + "\"}";
    }
}
