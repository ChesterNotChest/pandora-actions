package com.pandora.server.services;

import com.pandora.server.services.holiday.HolidayCalendarSource;
import com.pandora.server.services.holiday.LocalHolidaySnapshotSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** 将本地节假日快照接入公共日历服务。 */
@Configuration
public class HolidaySnapshotSourceConfig {
    @Bean
    @ConditionalOnMissingBean(name = "holidayCalendarSource")
    public HolidayCalendarSource holidayCalendarSource(
            @Value("${pandora.holiday.snapshot:classpath:holiday-calendar/snapshot.json}") String location) {
        return new LocalHolidaySnapshotSource(location, "holiday-cn-local");
    }
}
