package com.pandora.server.services;

import com.pandora.server.services.holiday.HolidayCalendarService;
import com.pandora.server.services.holiday.HolidayCalendarSource;
import com.pandora.server.services.holiday.HolidayCalendarSourcePlan;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;

/**
 * 公共节假日日历服务的装配。
 *
 * <p>优先使用 {@link HolidayCalendarSourcePlan}：主备快照均在本地加载，按日期
 * 优先使用主源，仅在主源不可信或不覆盖时使用可信备选。若未提供组合计划，则保持单来源装配；两者都未提供时服务
 * 仍可创建，所有日期如实返回 {@code UNKNOWN}。本类不创建网络客户端、不安排
 * 定时任务，也不读取远端数据。
 */
@Configuration
public class HolidayCalendarConfig {

    /**
     * 使用服务端共享 UTC 时钟创建节假日日历服务。
     *
     * <p>存在来源计划时由计划决定主备切换；否则沿用单来源行为。多个未限定来源
     * bean 仍属于装配错误，由 {@link ObjectProvider#getIfAvailable()} 明确失败。
     */
    @Bean
    public HolidayCalendarService holidayCalendarService(
            Clock clock,
            ObjectProvider<HolidayCalendarSourcePlan> plans,
            ObjectProvider<HolidayCalendarSource> sources) {
        HolidayCalendarSourcePlan plan = plans.getIfAvailable();
        if (plan != null) {
            return new HolidayCalendarService(clock, plan);
        }
        return new HolidayCalendarService(clock, sources.getIfAvailable());
    }
}
