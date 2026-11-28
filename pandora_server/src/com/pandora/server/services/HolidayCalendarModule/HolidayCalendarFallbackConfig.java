package com.pandora.server.services.HolidayCalendarModule;

import com.pandora.server.services.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.LocalHolidaySnapshotSource;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * 启动时使用的主备本地快照组合。
 *
 * <p>主源沿用已有的 {@code holidayCalendarSource} bean（holiday-cn 本地快照）；
 * 备选源固定从随服务分发的 holiday-calendar 本地快照读取。备选源故意不注册为
 * 独立 {@code HolidayCalendarSource} bean，避免与主源的
 * {@code @ConditionalOnMissingBean(HolidayCalendarSource.class)} 冲突；它只作为
 * 组合计划的一部分存在。其后台自动刷新由 {@link HolidayRemoteSourceConfig}
 * 使用同 sourceId 的远程适配器驱动，失败时保留这里成功加载的本地基线。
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
                fallbackLocation, "holiday-calendar");
        return new HolidayCalendarSourcePlan(primary.getIfAvailable(), fallback);
    }
}
