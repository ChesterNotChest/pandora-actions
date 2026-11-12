package com.pandora.server.services;

import com.pandora.server.services.holiday.HolidayCalendarSource;
import com.pandora.server.services.holiday.HolidayCalendarSourcePlan;
import com.pandora.server.services.holiday.LocalHolidaySnapshotSource;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 公共节假日日历的主源/备选源组合。
 *
 * <p>主源沿用已有的 {@code holidayCalendarSource} bean（holiday-cn 本地快照）；
 * 备选源固定从随服务分发的 holiday-calendar 本地快照读取。备选源故意不注册为
 * 独立 {@code HolidayCalendarSource} bean，避免与主源的
 * {@code @ConditionalOnMissingBean(HolidayCalendarSource.class)} 冲突；它只作为
 * 组合计划的一部分存在。
 *
 * <p>两处路径都是本地 classpath 或本地文件，构造时不读取网络。实际读取仍由
 * {@link com.pandora.server.services.holiday.HolidayCalendarService} 启动刷新时加载，主源不可用时可用于降级。
 */
@Configuration
public class HolidayCalendarFallbackConfig {

    @Bean
    @ConditionalOnMissingBean(HolidayCalendarSourcePlan.class)
    public HolidayCalendarSourcePlan holidayCalendarSourcePlan(
            @Qualifier("holidayCalendarSource")
            ObjectProvider<HolidayCalendarSource> primary,
            @Value("${pandora.holiday.fallback-snapshot:"
                    + "classpath:holiday-calendar/fallback-snapshot.json}") String fallbackLocation) {
        HolidayCalendarSource fallback = new LocalHolidaySnapshotSource(
                fallbackLocation, "holiday-calendar-local");
        return new HolidayCalendarSourcePlan(primary.getIfAvailable(), fallback);
    }
}
