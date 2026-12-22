package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.UserModule.EmployeeOnboardingPort;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessDate;


import com.pandora.server.services.UserDepartmentModule.UserAffiliationFacts;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.services.UserModule.UserOperations;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;

/**
 * 人员生命周期：录入、变更、离职、在岗计数，以及资料的读取与口令维护。
 *
 * <p>本类是公开 Service 门面：保留原有公开方法、全部重载与有效事务属性，
 * 业务实现整块位于 {@link UserOperations}（{@code services.UserModule} 包）。
 *
 * <h2>越权判定不在本模块</h2>
 *
 * <p>「谁能看谁、谁能改谁」由权限矩阵（{@code role_permission}）决定，
 * 本模块只在调用点向 {@code PermissionService} 问一句，<b>不自己写
 * 「是不是管理员」这类分支</b> —— 矩阵改一格，这里不用改代码。
 *
 * <p>矩阵之外还有一条本模块自己的限制：<b>人员新增与离职限管理员</b>，
 * 见 {@code backend--user}；它不随矩阵取值放宽。
 *
 * <h2>离职不是删除</h2>
 *
 * <p>离职把 {@code status} 置为 {@link AccountStatus#DISABLED}，记录连同他
 * 的历史一起留下 —— 历史任务、日志与报告都挂在这个用户上，删了人就断了线。
 *
 * <h2>本人改不了自己的职位、姓名与身份证号</h2>
 *
 * <p>资料修改接口对非管理员开放到「改自己」为止，但<b>职位、姓名、身份证号
 * 都不在可改字段内</b>：给自己升职不该由资料修改完成；姓名与身份证号属于
 * 身份信息，需求要求只有管理员能改。职位与身份字段都在 {@link #update} 里
 * 显式拦，本人的自助形状 {@link UserDtos.SelfUpdateRequest} 索性不提供它们。
 *
 * <h2>MBTI 是十六型闭集</h2>
 *
 * <p>先规范化为大写，再要求属于十六型；不再使用「四个大写字母」这种会把
 * {@code ABCD}、{@code EEEE} 放过去的弱校验。
 */
@Service
public class UserService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateAuthorization() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
    }

    private final UserOperations operations;
    private final EmployeeOnboardingPort onboarding;

    /** 门面注入真实实现对象；业务实现与全部私有辅助见 {@link UserOperations}。 */
    @Autowired
    public UserService(UserOperations operations, EmployeeOnboardingPort onboarding) {
        this.operations = operations;
        this.onboarding = onboarding;
    }

    /** 既有直接构造测试兼容；未注入首合同端口时创建显式失败，不绕过合同要求。 */
    @Deprecated
    public UserService(UserOperations operations) {
        this(operations, missingOnboardingPort());
    }

    private static EmployeeOnboardingPort missingOnboardingPort() {
        return (actor, request, invalidator) -> {
            throw ApiErrors.internalError("员工首份劳动合同端口未配置");
        };
    }

    /** 既有直接构造测试兼容；生产装配使用带实现的构造器。 */
    @Deprecated
    public UserService(UserRepository userRepository, PermissionService permissions,
                       SessionRevocation sessions, UserAffiliationFacts affiliationFacts,
                       UserLifecycleLockPort lifecycleLock,
                       OrganizationPersonnelOperations organization,
                       BusinessDate businessDate) {
        this(userRepository, permissions, sessions, affiliationFacts, lifecycleLock,
                organization, businessDate, AdminAuditRecorder.NOOP);
    }

    /** 既有直接构造测试兼容；生产装配使用带实现的构造器。 */
    public UserService(UserRepository userRepository, PermissionService permissions,
                       SessionRevocation sessions, UserAffiliationFacts affiliationFacts,
                       UserLifecycleLockPort lifecycleLock,
                       OrganizationPersonnelOperations organization,
                       BusinessDate businessDate,
                       AdminAuditRecorder audit) {
        this(new UserOperations(userRepository, permissions, sessions, affiliationFacts,
                lifecycleLock, organization, businessDate, audit), missingOnboardingPort());
    }

    /** 测试/装配可直接注入首合同端口。 */
    public UserService(UserRepository userRepository, PermissionService permissions,
                       SessionRevocation sessions, UserAffiliationFacts affiliationFacts,
                       UserLifecycleLockPort lifecycleLock,
                       OrganizationPersonnelOperations organization,
                       BusinessDate businessDate,
                       AdminAuditRecorder audit,
                       EmployeeOnboardingPort onboarding) {
        this(new UserOperations(userRepository, permissions, sessions, affiliationFacts,
                lifecycleLock, organization, businessDate, audit), onboarding);
    }

    /**
     * 人员列表（无内容关键词）。
     *
     * <p>保留既有签名供既有调用；实际读取委托给带关键词的重载。
     *
     * @param actor  操作者
     * @param page   页码，从 0 起
     * @param size   页大小
     * @param status 在岗状态筛选；缺省只看在岗
     * @return 分页摘要
     */
    @Transactional(readOnly = true)
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size, String status) {
        return operations.list(actor, page, size, status);
    }

    /**
     * 人员列表：状态筛选与内容关键词搜索。
     *
     * @param actor   操作者
     * @param page    页码，从 0 起
     * @param size    页大小
     * @param status  状态筛选：ENABLED、DISABLED 或 ALL；缺省 ENABLED
     * @param keyword 内容关键词；缺省/空白不限制
     * @return 分页摘要
     */
    @Transactional(readOnly = true)
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size,
                                             String status, String keyword) {
        return operations.list(actor, page, size, status, keyword);
    }

    @Transactional(readOnly = true)
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size,
                                             String status, String keyword, UserDtos.TableQuery query) {
        return operations.list(actor, page, size, status, keyword, query);
    }

    /** 组织维度的人员列表：部门、团队或员工池筛选。 */
    @Transactional(readOnly = true)
    public PageResult<UserDtos.Summary> listOrganizationMembers(UserFact actor, int page, int size,
            Integer departmentId, Integer teamId, boolean pool, String keyword) {
        return operations.listOrganizationMembers(actor, page, size, departmentId, teamId, pool, keyword);
    }

    /**
     * 人员详情。
     *
     * @param actor  操作者
     * @param userId 目标用户
     * @return 详情
     */
    @Transactional(readOnly = true)
    public UserDtos.Detail detail(UserFact actor, Long userId) {
        return operations.detail(actor, userId);
    }

    /**
     * 录入人员，并一次性交付系统生成的初始密码。
     *
     * <p>请求里若带了任何密码值，一律不采纳 —— 录入接口根本不接收密码字段。
     *
     * @param actor   操作者
     * @param request 录入请求
     * @return 一次性交付的初始密码
     */
    public UserDtos.InitialPasswordDelivered create(UserFact actor, UserDtos.CreateRequest request) {
        return onboarding.createEmployeeWithFirstContract(actor, request, this::invalidateAuthorization);
    }

    /**
     * 变更人员资料（管理端使用）。
     *
     * @param actor   操作者
     * @param userId  目标用户
     * @param request 变更请求
     * @return 变更后的详情
     */
    @Transactional
    public UserDtos.Detail update(UserFact actor, Long userId, UserDtos.UpdateRequest request) {
        invalidateAuthorization();
        return operations.update(actor, userId, request);
    }

    /**
     * 本人变更自己的资料。
     *
     * @param actor   操作者本人
     * @param request 变更请求
     * @return 变更后的详情
     */
    @Transactional
    public UserDtos.Detail updateSelf(UserFact actor, UserDtos.SelfUpdateRequest request) {
        invalidateAuthorization();
        return operations.updateSelf(actor, request);
    }

    /**
     * 办理离职：置 {@code DISABLED}，记录保留，并撤销目标的全部会话。
     *
     * @param actor  操作者
     * @param userId 目标用户
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public void disable(UserFact actor, Long userId) {
        operations.disable(actor, userId);
    }

    /**
     * 在岗人数。
     *
     * @param actor 操作者
     * @return 在岗人数
     */
    @Transactional(readOnly = true)
    public UserDtos.ActiveCount activeCount(UserFact actor) {
        return operations.activeCount(actor);
    }

    /**
     * 本人改密：先核验当前口令，再按口令策略收新口令。
     *
     * @param actor           操作者本人
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     */
    @Transactional
    public void changeOwnPassword(UserFact actor, String currentPassword, String newPassword) {
        operations.changeOwnPassword(actor, currentPassword, newPassword);
    }

    /**
     * 管理员重置他人口令：新口令在本次响应里交付一次，之后读不出来。
     *
     * @param actor        操作者
     * @param targetUserId 目标用户
     * @return 一次性交付的新口令
     */
    @Transactional
    public UserDtos.InitialPasswordDelivered resetPassword(UserFact actor, Long targetUserId) {
        return operations.resetPassword(actor, targetUserId);
    }

    /**
     * 在职天数：账号创建时刻的东八区业务日历日到今天（同一业务时区）的
     * 自然日差，同日为 0，不为负。纯派生值，不落库，随每次读取实时计算。
     * 签名保留在门面，算法复用 {@link UserOperations#employmentDays} 同一实现。
     */
    public static long employmentDays(Instant createdAt, LocalDate today, ZoneId zone) {
        return UserOperations.employmentDays(createdAt, today, zone);
    }
}
