package com.pandora.server.services.HolidayCalendarModule;

import com.pandora.server.services.*;

import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarOperations;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarSourcePlan;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;

import java.util.Objects;
import java.util.function.Supplier;

/**
 * 节假日来源的后端定时刷新。
 *
 * <p>启动时服务先加载随包分发的本地快照；本任务在初始延迟后用远程适配器刷新，
 * 此后按固定间隔执行。每次刷新都重新计算各来源“最早记录年份到当前年份”的年度
 * 窗口，数量固定，绝不按查询日期发请求。失败由
 * {@link HolidayCalendarOperations} 保留上一份成功快照（包括启动时的本地基线），
 * 并在下一次刷新重试。
 */
public class HolidayCalendarRefreshJob {

    private static final Logger log = LoggerFactory.getLogger(HolidayCalendarRefreshJob.class);

    private final HolidayCalendarOperations service;
    private final Supplier<HolidayCalendarSourcePlan> planSupplier;

    public HolidayCalendarRefreshJob(HolidayCalendarOperations service,
                                     Supplier<HolidayCalendarSourcePlan> planSupplier) {
        this.service = Objects.requireNonNull(service, "service");
        this.planSupplier = Objects.requireNonNull(planSupplier, "planSupplier");
    }

    @Scheduled(
            initialDelayString = "${pandora.holiday.refresh.initial-delay-ms:60000}",
            fixedDelayString = "${pandora.holiday.refresh.interval-ms:86400000}")
    public void scheduledRefresh() {
        refreshNow();
    }

    /** 手工触发一次刷新；测试和运维诊断可直接调用。 */
    public void refreshNow() {
        try {
            HolidayCalendarSourcePlan plan = Objects.requireNonNull(
                    planSupplier.get(), "节假日来源计划");
            service.refresh(plan);
            log.info("节假日来源自动刷新已执行: sources={}",
                    plan.primary() == null ? "none" : plan.primary().sourceId());
        } catch (RuntimeException ex) {
            log.error("节假日来源自动刷新异常，保留上一份成功快照", ex);
        }
    }
}
