package com.pandora.server.services.HolidayCalendarModule;

import com.pandora.server.services.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.LocalHolidaySnapshotSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 随服务分发的 holiday-cn 本地快照。
 *
 * <p>本地快照是启动时的立即可用基线，也是开发、测试和离线环境的来源。生产开启
 * 自动抓取后，后台刷新会用同 sourceId 的远程结果替换或保留它；刷新失败不会
 * 清空本地基线。
 */
@Configuration
public class HolidaySnapshotSourceConfig {
    @Bean
    @ConditionalOnMissingBean(name = "holidayCalendarSource")
    public HolidayCalendarSource holidayCalendarSource(
            @Value("${pandora.holiday.snapshot:classpath:holiday-calendar/snapshot.json}") String location) {
        return new LocalHolidaySnapshotSource(location, "holiday-cn");
    }
}
