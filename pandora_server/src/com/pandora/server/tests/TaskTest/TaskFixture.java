package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakeActorFacts;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.tests.TagTargetTest.FakeTagTargetRepository;
import com.pandora.server.tests.TagTest.FakeTagRepository;
import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;
import com.pandora.server.tests.UserTest.FakeUserLifecycleLock;
import com.pandora.server.tests.shared.FakeOrganizationFacts;

import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

/**
 * 服务层测试的共用装配：内存仓储 + 职位替身 + 权限矩阵替身 + 组织事实替身 + 固定时钟。
 *
 * <p>时钟固定，使「创建时间」与默认统计月份都是确定值 —— 否则完成率的用例会在
 * 月初与月末的临界时刻偶发失败，而那种失败极难复现。
 *
 * <p>默认登记五个职位；审核判定按当前负责人与组织事实实时解析，不依赖账号集合是否
 * 被查询。需要模拟职位变化时用 {@code actors.role(...)}；需要证明审核路径不查询实际
 * 账号集合时用 {@link FakeActorFacts#failOnActualAccountCollectionQuery()}。
 *
 * <p>权限矩阵使用 {@link FakePermissionCriteria#authoritativeMatrix()}，与
 * {@code role_permission} 的种子值同源；职位事实来自 {@link FakeActorFacts}。
 * 组织事实默认登记部门 10 与团队 20：老总/队长/员工归属部门 10，队长与员工归属
 * 团队 20。用例需要不同归属时必须显式覆盖，不能把默认组织树当成业务事实。
 */
public final class TaskFixture {

    public static final long 管理员 = 1L;
    public static final long 创始人 = 2L;
    public static final long 老总 = 3L;
    public static final long 队长 = 4L;
    public static final long 员工 = 5L;

    /** 东八区 2026-10-16 10:00 —— 当前自然月为 2026-10。 */
    public static final Clock FIXED_CLOCK = Clock.fixed(
            Instant.parse("2026-10-16T02:00:00Z"), ZoneId.of("Asia/Shanghai"));

    public final FakeTaskRepository repository = new FakeTaskRepository();
    public final FakeTagRepository tagRepository = new FakeTagRepository();
    public final FakeTagTargetRepository tagTargetRepository = new FakeTagTargetRepository(tagRepository);
    public final FakeActorFacts actors;
    public final FakePermissionCriteria criteria = FakePermissionCriteria.authoritativeMatrix();
    public final FakeOrganizationFacts organization = new FakeOrganizationFacts();
    public final FakeTaskOrganizationFacts orgFacts = new FakeTaskOrganizationFacts()
            .person(管理员, Role.ADMIN, true, null, null)
            .person(创始人, Role.FOUNDER, true, null, null)
            .person(老总, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(队长, Role.TEAM_LEAD, true, 10, 20)
            .person(员工, Role.EMPLOYEE, true, 10, 20)
            .department(10, 老总, true)
            .team(20, 10, 队长, true);
    public final OrganizationHierarchy hierarchy = new OrganizationHierarchy(orgFacts);
    public final TaskReviewerResolver reviewers = new TaskReviewerResolver(orgFacts, hierarchy);
    public final FakeTaskUserRepository taskUsers;
    public final TaskPermission taskPermission;
    public final BusinessTime businessTime;
    public final FakeUserLifecycleLock lifecycleLock = new FakeUserLifecycleLock();
    public final TaskUserService taskUserService;
    public final TaskService service;

    public TaskFixture() {
        this(new FakeActorFacts()
                .admin(管理员)
                .founder(创始人)
                .departmentHead(老总)
                .teamLead(队长)
                .employee(员工));
    }

    public TaskFixture(FakeActorFacts actors) {
        this(actors, FIXED_CLOCK);
    }

    /** 用可替换的时钟构造，便于验证东八区业务日边界；权限事实仍走同一套替身。 */
    public TaskFixture(FakeActorFacts actors, Clock clock) {
        this.actors = actors;
        this.taskUsers = new FakeTaskUserRepository(repository);
        repository.bindAssociatedTasks(taskUsers::taskIdsAssociatedWith);
        this.taskPermission = new TaskPermission(orgFacts, hierarchy, reviewers, taskUsers, criteria);
        repository.bindViewPredicate(taskPermission::canView);
        this.businessTime = new BusinessTime(clock, ZoneId.of("+08:00"));
        com.pandora.server.services.TagTargetModule.TagProjection tagProjection =
                new com.pandora.server.services.TagTargetModule.TagProjection(tagTargetRepository);
        com.pandora.server.services.NotificationModule.NotificationOperations notices =
                org.mockito.Mockito.mock(com.pandora.server.services.NotificationModule.NotificationOperations.class);
        com.pandora.server.services.TaskModule.TaskWriteDepartmentLock writeLock =
                TestTaskWriteLocks.with(repository);
        this.taskUserService = new TaskUserService(new com.pandora.server.services.TaskUserModule.TaskUserOperations(
                taskUsers, repository, taskPermission, organization, businessTime, lifecycleLock,
                tagProjection, com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, notices, writeLock));
        this.service = new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(
                repository, taskPermission, orgFacts, hierarchy, reviewers, (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(taskUserService, "operations"),
                businessTime, tagProjection, tagRepository, tagTargetRepository,
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, notices, writeLock));

        organization.role(管理员, Role.ADMIN)
                .role(创始人, Role.FOUNDER)
                .role(老总, Role.DEPARTMENT_HEAD)
                .role(队长, Role.TEAM_LEAD)
                .role(员工, Role.EMPLOYEE);
    }

    private static final ZoneOffset BUSINESS_OFFSET = ZoneOffset.ofHours(8);

    public static TaskCreateRequest createRequest(String name, LocalDateTime start, LocalDateTime end) {
        return createRequest(name, start, end, null);
    }

    public static TaskCreateRequest createRequest(String name,
                                           String detail,
                                           LocalDateTime start,
                                           LocalDateTime end,
                                           List<Long> assigneeUserIds) {
        return new TaskCreateRequest(name, detail,
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                assigneeUserIds);
    }

    public static TaskCreateRequest createRequest(String name,
                                           LocalDateTime start,
                                           LocalDateTime end,
                                           List<Long> assigneeUserIds) {
        return createRequest(name, "详情", start, end, assigneeUserIds);
    }

    public static TaskCreateRequest createRequest(String name,
                                           LocalDateTime start,
                                           LocalDateTime end,
                                           List<Long> assigneeUserIds,
                                           Integer departmentId) {
        return new TaskCreateRequest(name, "详情",
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                assigneeUserIds, departmentId);
    }

    public static TaskEditRequest editRequest(String name, LocalDateTime start, LocalDateTime end) {
        return new TaskEditRequest(name, "详情",
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET));
    }

    /** 创建请求（带全天标记）；业务时区墙钟按 +08:00 换成绝对时刻。 */
    public static TaskCreateRequest createRequest(String name, LocalDateTime start, LocalDateTime end,
                                           boolean allDay) {
        return new TaskCreateRequest(name, "详情",
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                null, allDay);
    }

    /** 根用户显式部门 + 全天标记；关联人必填由调用方给出。 */
    public static TaskCreateRequest createRequest(String name, LocalDateTime start, LocalDateTime end,
                                           List<Long> assigneeUserIds, Integer departmentId,
                                           boolean allDay) {
        return new TaskCreateRequest(name, "详情",
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                assigneeUserIds, departmentId, allDay, null, null);
    }

    /** 编辑请求（三态全天标记）：{@code null} 表示不改写。 */
    public static TaskEditRequest editRequest(String name, LocalDateTime start, LocalDateTime end,
                                       Boolean allDay) {
        return new TaskEditRequest(name, "详情",
                OffsetDateTime.ofInstant(start.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                OffsetDateTime.ofInstant(end.toInstant(BUSINESS_OFFSET), BUSINESS_OFFSET),
                allDay);
    }

    public static TaskCreateRequest createRequest(String name,
                                           String detail,
                                           Instant start,
                                           Instant end,
                                           List<Long> assigneeUserIds) {
        return new TaskCreateRequest(name, detail,
                start.atOffset(BUSINESS_OFFSET), end.atOffset(BUSINESS_OFFSET), assigneeUserIds);
    }

    public static TaskEditRequest editRequest(String name, Instant start, Instant end) {
        return new TaskEditRequest(name, "详情",
                start.atOffset(BUSINESS_OFFSET), end.atOffset(BUSINESS_OFFSET));
    }

    /** 编辑请求（绝对时刻 + 三态全天标记）。 */
    public static TaskEditRequest editRequest(String name, Instant start, Instant end, Boolean allDay) {
        return new TaskEditRequest(name, "详情",
                start.atOffset(BUSINESS_OFFSET), end.atOffset(BUSINESS_OFFSET), allDay);
    }

    /** 带初始标签的创建请求；关联人为空，用于隔离标签写入。 */
    public static TaskCreateRequest createRequestWithInitialTags(String name, List<Long> initialTagIds) {
        return new TaskCreateRequest(name, "详情",
                at(1).atOffset(BUSINESS_OFFSET), at(2).atOffset(BUSINESS_OFFSET),
                null, null, false, initialTagIds, null);
    }

    /** 固定时钟当月内的一天，用于构造确定的起止时间。 */
    public static LocalDateTime at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0);
    }

    /** 同一天的 UTC 瞬时（业务时区 +08:00 的 09:00）。 */
    public static Instant atInstant(int day) {
        return at(day).toInstant(BUSINESS_OFFSET);
    }
}
