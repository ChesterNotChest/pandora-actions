package com.pandora.server.tests;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.TaskPermission;
import com.pandora.server.services.TaskReviewPolicy;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.List;

/**
 * 服务层测试的共用装配：内存仓储 + 职位替身 + 权限矩阵替身 + 组织事实替身 + 固定时钟。
 *
 * <p>时钟固定，使「创建时间」与默认统计月份都是确定值 —— 否则完成率的用例会在
 * 月初与月末的临界时刻偶发失败，而那种失败极难复现。
 *
 * <p>默认登记五个职位，但审核判定只看职位层级，不依赖这些账号是否存在。需要模拟
 * 职位变化时用 {@code actors.role(...)}；需要证明审核路径不查询实际账号集合时用
 * {@link FakeActorFacts#failOnActualAccountCollectionQuery()}。
 *
 * <p>权限矩阵使用 {@link FakePermissionCriteria#authoritativeMatrix()}，与
 * {@code role_permission} 的种子值同源；职位事实来自 {@link FakeActorFacts}。
 * 组织事实默认只登记这五名用户，<b>不</b>假设任何团队或部门归属：
 * 团队与部门必须由用例显式登记，否则「成员必须归属团队所属部门」这条约束会因为
 * 替身里的默认值而被悄悄满足。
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
    final FakePermissionCriteria criteria = FakePermissionCriteria.authoritativeMatrix();
    final FakeOrganizationFacts organization = new FakeOrganizationFacts();
    final FakeTaskUserRepository taskUsers;
    final TaskReviewPolicy reviewPolicy = new TaskReviewPolicy();
    final TaskPermission taskPermission;
    final BusinessDate businessDate;
    final TaskUserService taskUserService;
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
        this(actors, FIXED_CLOCK);
    }

    /** 用可替换的时钟构造，便于验证东八区业务日边界；权限事实仍走同一套替身。 */
    TaskFixture(FakeActorFacts actors, Clock clock) {
        this.actors = actors;
        this.taskUsers = new FakeTaskUserRepository(repository);
        repository.bindAssociatedTasks(taskUsers::taskIdsAssociatedWith);
        this.taskPermission = new TaskPermission(actors, criteria, taskUsers);
        this.businessDate = new BusinessDate(clock, "+08:00");
        this.taskUserService = new TaskUserService(
                taskUsers, repository, taskPermission, organization, businessDate);
        this.service = new TaskService(
                repository, taskPermission, actors, reviewPolicy, taskUserService, clock);

        organization.role(管理员, Role.ADMIN)
                .role(创始人, Role.FOUNDER)
                .role(老总, Role.DEPARTMENT_HEAD)
                .role(队长, Role.TEAM_LEAD)
                .role(员工, Role.EMPLOYEE);
    }

    static TaskCreateRequest createRequest(String name, LocalDateTime start, LocalDateTime end) {
        return createRequest(name, start, end, null);
    }

    static TaskCreateRequest createRequest(String name,
                                           LocalDateTime start,
                                           LocalDateTime end,
                                           List<Long> assigneeUserIds) {
        return new TaskCreateRequest(name, "详情", start, end, assigneeUserIds);
    }

    static TaskEditRequest editRequest(String name, LocalDateTime start, LocalDateTime end) {
        return new TaskEditRequest(name, "详情", start, end);
    }

    /** 固定时钟当月内的一天，用于构造确定的起止时间。 */
    static LocalDateTime at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0);
    }
}
