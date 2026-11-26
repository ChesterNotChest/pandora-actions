package com.pandora.server.services.HolidayCalendarModule;

import com.pandora.server.services.*;

import com.pandora.server.services.shared.BusinessDate;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRemoteSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import com.pandora.server.services.HolidayCalendarModule.HolidayCnRemoteSource;
import com.pandora.server.services.HolidayCalendarModule.HolidayHttpTransport;
import com.pandora.server.services.HolidayCalendarModule.HolidaySourceYears;
import com.pandora.server.services.HolidayCalendarModule.JdkHolidayHttpTransport;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.TaskScheduler;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;

import java.time.Clock;
import java.time.Duration;
import java.util.List;

/**
 * 后端自动驱动两个第三方年度来源的装配。
 *
 * <p>默认关闭；生产 profile 打开。两个适配器分别解析 holiday-cn 与
 * holiday-calendar 的年度 JSON，统一实现 {@link HolidayCalendarSource}。服务启动
 * 先使用本地快照，后台任务从各来源最早记录年份抓到当前年份并整体替换；查询
 * 路径不会触发 HTTP。
 */
@Configuration
@EnableScheduling
@ConditionalOnProperty(prefix = "pandora.holiday.remote", name = "enabled",
        havingValue = "true")
public class HolidayRemoteSourceConfig {

    /** 单个后台刷新线程；不与其他业务共享调度线程池。 */
    @Bean
    @ConditionalOnMissingBean(TaskScheduler.class)
    public TaskScheduler holidayCalendarTaskScheduler() {
        ThreadPoolTaskScheduler scheduler = new ThreadPoolTaskScheduler();
        scheduler.setPoolSize(1);
        scheduler.setThreadNamePrefix("holiday-refresh-");
        scheduler.setWaitForTasksToCompleteOnShutdown(true);
        scheduler.initialize();
        return scheduler;
    }

    @Bean
    @ConditionalOnMissingBean(HolidayHttpTransport.class)
    public HolidayHttpTransport holidayHttpTransport(
            @Value("${pandora.holiday.remote.connect-timeout-ms:3000}") long connectTimeoutMs,
            @Value("${pandora.holiday.remote.read-timeout-ms:8000}") long readTimeoutMs,
            @Value("${pandora.holiday.remote.max-bytes:1048576}") int maxBytes) {
        return new JdkHolidayHttpTransport(
                Duration.ofMillis(connectTimeoutMs),
                Duration.ofMillis(readTimeoutMs),
                maxBytes);
    }

    @Bean
    @ConditionalOnMissingBean(name = "holidayCalendarRefreshJob")
    public HolidayCalendarRefreshJob holidayCalendarRefreshJob(
            HolidayCalendarOperations service,
            HolidayHttpTransport http,
            Clock clock,
            BusinessDate businessDate,
            @Value("${pandora.holiday.remote.holiday-cn-earliest-year:"
                    + HolidayCnRemoteSource.EARLIEST_YEAR + "}") int holidayCnEarliestYear,
            @Value("${pandora.holiday.remote.holiday-calendar-earliest-year:"
                    + HolidayCalendarRemoteSource.EARLIEST_YEAR + "}")
            int holidayCalendarEarliestYear,
            @Value("${pandora.holiday.remote.holiday-cn-url:"
                    + HolidayCnRemoteSource.DEFAULT_URL_TEMPLATE + "}") String holidayCnUrl,
            @Value("${pandora.holiday.remote.holiday-calendar-url:"
                    + HolidayCalendarRemoteSource.DEFAULT_URL_TEMPLATE + "}")
            String holidayCalendarUrl) {
        return new HolidayCalendarRefreshJob(service, () -> {
            List<Integer> holidayCnYears = HolidaySourceYears.resolve(
                    holidayCnEarliestYear, businessDate.today());
            List<Integer> holidayCalendarYears = HolidaySourceYears.resolve(
                    holidayCalendarEarliestYear, businessDate.today());
            HolidayCalendarSource primary = new HolidayCnRemoteSource(
                    "holiday-cn", holidayCnUrl, holidayCnYears, http, clock);
            HolidayCalendarSource fallback = new HolidayCalendarRemoteSource(
                    "holiday-calendar", holidayCalendarUrl, holidayCalendarYears, http, clock);
            return new HolidayCalendarSourcePlan(primary, fallback);
        });
    }
}
