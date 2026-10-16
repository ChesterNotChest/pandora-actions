package com.pandora.server.tests;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.services.TaskPermission;
import com.pandora.server.services.TaskReviewPolicy;
import com.pandora.server.services.TaskService;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;

/**
 * 服务层测试的共用装配：内存仓储 + 职位替身 + 固定时钟。
 *
 * <p>时钟固定，使「创建时间」与默认统计月份都是确定值 —— 否则完成率的用例会在
 * 月初与月末的临界时刻偶发失败，而那种失败极难复现。
 *
 * <p>默认把五个职位都登记上，因此「有可用审核人」是常态；需要「无人可审」的场景
 * 用 {@link #TaskFixture(FakeActorFacts)} 只登记创建者本人。
 */
final class TaskFixture {

    static final long 管理员 = 1L;
    static final long 创始人 = 2L;
    static final long 老总 = 3L;
    static final long 队长 = 4L;
    static final long 员工 = 5L;

    /** 东八区 2026-10-16 10:00 —— 当前自然月为 2026-10。 */
    static final Clock FIXED_CLOCK = Clock.fixed(
            Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("Asia/Shanghai"));

    final FakeTaskRepository repository = new FakeTaskRepository();
    final FakeActorFacts actors;
    final TaskReviewPolicy reviewPolicy = new TaskReviewPolicy();
    final TaskService service;

    TaskFixture() {
        this(new FakeActorFacts()
                .admin(管理员)
                .founder(创始人)
                .departmentHead(老总)
                .teamLead(队长)
                .employee(员工));
    }

    TaskFixture(FakeActorFacts actors) {
        this.actors = actors;
        this.service = new TaskService(
                repository, new TaskPermission(actors), actors, reviewPolicy, FIXED_CLOCK);
    }

    static TaskCreateRequest createRequest(String name, LocalDateTime start, LocalDateTime end) {
        return new TaskCreateRequest(name, "详情", start, end);
    }

    static TaskEditRequest editRequest(String name, LocalDateTime start, LocalDateTime end) {
        return new TaskEditRequest(name, "详情", start, end);
    }

    /** 固定时钟当月内的一天，用于构造确定的起止时间。 */
    static LocalDateTime at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0);
    }
}
