package com.pandora.server.services.UserModule;






import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import com.pandora.server.services.UserDepartmentModule.UserAffiliationFacts;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.repositories.UserRepository.UserTableQuery;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.requests.UserListRow;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Autowired;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;
import com.pandora.server.services.UserService;

/**
 * 人员生命周期：录入、变更、离职、在岗计数，以及资料的读取与口令维护。
 *
 * <h2>越权判定不在本模块</h2>
 *
 * <p>「谁能看谁、谁能改谁」由权限矩阵（{@code role_permission}）决定，
 * 本模块只在调用点向 {@link PermissionService} 问一句，<b>不自己写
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
@Component
public class UserOperations {

    /** 列表页大小上限：防止一次把整张表拉出来。 */
    private static final int MAX_PAGE_SIZE = 100;

    /** 身份证号形状：17 位数字 + 数字或 X，长度固定 18。 */
    private static final Pattern ID_CARD_PATTERN = Pattern.compile("[0-9]{17}[0-9X]");

    /** GB 11643 校验位加权因子，按前 17 位从左到右。 */
    private static final int[] ID_CARD_WEIGHTS = {7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2};

    /** 余数到校验字符的映射：0→1，1→0，2→X，3→9 …… 10→2。 */
    private static final String ID_CARD_CHECK_CODES = "10X98765432";

    /**
     * 姓名允许的字符：汉字（基本区、扩展 A、兼容表意文字）与间隔号 {@code ·}。
     *
     * <p>字母、数字、空格、连字符、撇号、emoji、换行和控制字符都不在集合内；
     * 首尾空白在匹配前已去掉，但原始首尾的换行/制表符会先被显式拒绝，不能靠
     * trim 悄悄吞掉。
     */
    private static final Pattern NAME_PATTERN = Pattern.compile(
            "^[\\u3400-\\u4DBF\\u4E00-\\u9FFF\\uF900-\\uFAFF\\u00B7]+$");

    /** 中国大陆手机号：11 位 ASCII，1 开头，第二位 3–9。 */
    private static final Pattern PHONE_PATTERN = Pattern.compile("^1[3-9][0-9]{9}$");

    /** 邮箱形状：单个 @，本地段与域名段非空，顶级域至少两位字母。 */
    private static final Pattern EMAIL_PATTERN =
            Pattern.compile("^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$");

    /** 邮箱长度上限，与列宽一致。 */
    private static final int MAX_EMAIL_LENGTH = 128;

    /** 生日的合理下界：早于它一律视为录入错误，不是「更早出生」。 */
    private static final LocalDate MIN_BIRTHDAY = LocalDate.of(1900, 1, 1);

    /** 姓名上限按 trim 后的 Unicode 代码点计，和 JSON Schema maxLength 对齐。 */
    private static final int MAX_NAME_CODE_POINTS = 32;

    /** 十六型 MBTI 的规范大写集合；未列入的四个字母组合一律拒绝。 */
    private static final Set<String> MBTI_TYPES = Set.of(
            "ISTJ", "ISFJ", "INFJ", "INTJ",
            "ISTP", "ISFP", "INFP", "INTP",
            "ESTP", "ESFP", "ENFP", "ENTP",
            "ESTJ", "ESFJ", "ENFJ", "ENTJ");

    private final UserRepository userRepository;
    private UserTableQuery tableQuery;

    @Autowired
    public void setTableQuery(UserTableQuery tableQuery) {
        this.tableQuery = tableQuery;
    }
    private final PermissionService permissions;
    private final SessionRevocation sessions;
    private final UserAffiliationFacts affiliationFacts;
    private final UserLifecycleLockPort lifecycleLock;
    private final BusinessDate businessDate;
    private final AdminAuditRecorder audit;
    private final OrganizationPersonnelOperations organization;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public UserOperations(UserRepository userRepository, PermissionService permissions,
                       SessionRevocation sessions, UserAffiliationFacts affiliationFacts,
                       UserLifecycleLockPort lifecycleLock,
                       OrganizationPersonnelOperations organization,
                       BusinessDate businessDate) {
        this(userRepository, permissions, sessions, affiliationFacts, lifecycleLock,
                organization, businessDate, AdminAuditRecorder.NOOP);
    }

    public UserOperations(UserRepository userRepository, PermissionService permissions,
                       SessionRevocation sessions, UserAffiliationFacts affiliationFacts,
                       UserLifecycleLockPort lifecycleLock,
                       OrganizationPersonnelOperations organization,
                       BusinessDate businessDate,
                       AdminAuditRecorder audit) {
        this.userRepository = userRepository;
        this.permissions = permissions;
        this.sessions = sessions;
        this.affiliationFacts = affiliationFacts;
        this.lifecycleLock = lifecycleLock;
        this.organization = java.util.Objects.requireNonNull(organization);
        this.businessDate = businessDate;
        this.audit = audit;
    }

    @Autowired
    public UserOperations(UserRepository users, PermissionService permissions, SessionRevocation sessions,
            UserAffiliationFacts affiliations, UserLifecycleLockPort locks, BusinessDate date,
            AdminAuditRecorder audit, OrganizationPersonnelOperations organization) {
        this(users, permissions, sessions, affiliations, locks, organization, date, audit);
    }

    /**
     * 人员列表（无内容关键词）。
     *
     * <p>保留既有签名供既有调用；实际读取委托给带关键词的重载。
     *
     * @param actor  操作者
     * @param page   页码，从 0 起
     * @param size   页大小
     * @param status 在职状态筛选；缺省只看在岗
     * @return 分页摘要
     */
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size, String status) {
        return list(actor, page, size, status, null);
    }

    /**
     * 人员列表：状态筛选与内容关键词搜索。
     *
     * <p>关键词在姓名、登录名、电话三个字段之间 OR；与状态、查看权限、逻辑删除
     * 条件 AND。关键词先 trim，缺省/空白不限制内容；{@code %}/{@code _} 由
     * {@link #escapeLike(String)} 转成字面量，不进入正则或通配符语义。
     *
     * <p>列表只取摘要投影 {@link UserListRow}，不把完整用户实体载入持久化上下文。
     *
     * @param actor   操作者
     * @param page    页码，从 0 起
     * @param size    页大小
     * @param status  状态筛选：ENABLED、DISABLED 或 ALL；缺省 ENABLED
     * @param keyword 内容关键词；缺省/空白不限制
     * @return 分页摘要
     */
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size,
                                             String status, String keyword) {
        if (tableQuery != null) {
            return list(actor, page, size, status, keyword,
                    new UserDtos.TableQuery(null, null, null, null, null, null, null, null, null, false));
        }
        StatusFilter filter = parseStatusFilter(status);
        // 集合读取用与详情同一个资源准则；矩阵里 user 的 view 是「完全放行」，
        // 但判定仍走矩阵，不在代码里写死「所有人都能看」。
        permissions.require(actor, PermissionOperation.view, PermissionResource.user,
                ResourceFacts.ownedBy(actor));
        String content = keyword == null ? "" : keyword.trim();
        PageRequest request = PageRequest.of(
                Math.max(page, 0),
                Math.min(Math.max(size, 1), MAX_PAGE_SIZE),
                // 排序以主键兜底：同一职位的人很多，只按职位排会让跨页顺序漂移。
                Sort.by(Sort.Direction.ASC, "id"));
        Page<UserListRow> found = userRepository.findByStatusFilterAndKeyword(
                filter.allStatuses(), filter.status(), escapeLike(content), request);
        return PageResult.of(found.getContent().stream().map(UserOperations::toSummary).toList(),
                request.getPageNumber(), request.getPageSize(), found.getTotalElements());
    }

    /** Validates the public table query before constructing any database predicates. */
    public PageResult<UserDtos.Summary> list(UserFact actor, int page, int size, String status,
                                             String keyword, UserDtos.TableQuery input) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.user,
                ResourceFacts.ownedBy(actor));
        if (input.departmentId() != null && input.departmentId() <= 0)
            throw BusinessException.invalid("departmentId", "必须为正数");
        if (input.teamId() != null && input.teamId() <= 0)
            throw BusinessException.invalid("teamId", "必须为正数");
        if (input.pool() && (input.departmentId() != null || input.teamId() != null))
            throw BusinessException.invalid("pool", "员工池不能同时筛选组织");
        if (input.statuses() != null && status != null) {
            throw BusinessException.invalid("statuses", "不能与 status 同时使用");
        }
        if (input.statuses() != null && input.statuses().isEmpty())
            throw BusinessException.invalid("statuses", "至少选择一个状态");
        if (input.positions() != null && input.positions().isEmpty())
            throw BusinessException.invalid("positions", "至少选择一个职位");
        Set<AccountStatus> statuses = new java.util.HashSet<>();
        if (input.statuses() != null && !input.statuses().isEmpty()) {
            for (String value : input.statuses()) {
                try { statuses.add(AccountStatus.valueOf(value)); }
                catch (IllegalArgumentException | NullPointerException ex) {
                    throw BusinessException.invalid("statuses", "在岗状态取值非法");
                }
            }
        } else {
            StatusFilter legacy = parseStatusFilter(status);
            if (!legacy.allStatuses()) statuses.add(legacy.status());
        }
        Set<Position> positions = new java.util.HashSet<>();
        if (input.positions() != null) {
            for (String value : input.positions()) {
                try { positions.add(Position.valueOf(value)); }
                catch (IllegalArgumentException | NullPointerException ex) {
                    throw BusinessException.invalid("positions", "职位取值非法");
                }
            }
        }
        String sort = input.sortBy() == null ? "userId" : input.sortBy();
        if (!Set.of("realName", "position", "username", "phone", "status", "userId").contains(sort))
            throw BusinessException.invalid("sortBy", "排序字段非法");
        String direction = input.sortDirection() == null ? "ASC" : input.sortDirection();
        if (!Set.of("ASC", "DESC").contains(direction))
            throw BusinessException.invalid("sortDirection", "排序方向非法");
        UserTableQuery.Filter filter = new UserTableQuery.Filter(
                tableText(keyword, "keyword", 128), tableText(input.realName(), "realName", 32),
                tableText(input.username(), "username", 64), tableText(input.phone(), "phone", 32),
                positions, statuses, sort, "DESC".equals(direction),
                input.departmentId(), input.teamId(), input.pool());
        PageRequest request = PageRequest.of(Math.max(page, 0), Math.min(Math.max(size, 1), MAX_PAGE_SIZE));
        Page<UserListRow> found = tableQuery.find(filter, request);
        return PageResult.of(found.getContent().stream().map(UserOperations::toSummary).toList(),
                request.getPageNumber(), request.getPageSize(), found.getTotalElements());
    }

    private static String tableText(String value, String field, int max) {
        String normalized = value == null ? "" : value.trim();
        if (normalized.codePointCount(0, normalized.length()) > max)
            throw BusinessException.invalid(field, "查询文本过长");
        return normalized;
    }
    public PageResult<UserDtos.Summary> listOrganizationMembers(UserFact actor, int page, int size,
            Integer departmentId, Integer teamId, boolean pool, String keyword) {
        if (tableQuery != null) {
            return list(actor, page, size, null, keyword,
                    new UserDtos.TableQuery(null, null, null, null, null, null, null, departmentId, teamId, pool));
        }
        permissions.require(actor, PermissionOperation.view, PermissionResource.user, ResourceFacts.ownedBy(actor));
        if(departmentId!=null && departmentId<=0) throw BusinessException.invalid("departmentId","必须为正数");
        if(teamId!=null && teamId<=0) throw BusinessException.invalid("teamId","必须为正数");
        if(pool && (departmentId!=null || teamId!=null)) throw BusinessException.invalid("pool","员工池不能同时筛选组织");
        var request=PageRequest.of(Math.max(page,0),Math.min(Math.max(size,1),MAX_PAGE_SIZE),Sort.by("id"));
        var found=userRepository.findOrganizationMembers(departmentId,teamId,pool,escapeLike(keyword==null?"":keyword.trim()),request);
        return PageResult.of(found.getContent().stream().map(UserOperations::toSummary).toList(),request.getPageNumber(),request.getPageSize(),found.getTotalElements());
    }

    /**
     * 人员详情。
     *
     * @param actor  操作者
     * @param userId 目标用户
     * @return 详情
     */
    public UserDtos.Detail detail(UserFact actor, Long userId) {
        User target = requireExisting(userId);
        permissions.require(actor, PermissionOperation.view, PermissionResource.user,
                ResourceFacts.ownedBy(factOf(target)));
        // 目标存在与查看权限都已通过，才读取组织归属，避免用 403/404 差异泄露关系。
        return toDetail(target, affiliationFacts.find(target.getId()));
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
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.USER_CREATE, null, AuditSnapshot.empty());
        try {
            requireAdministrator(actor);

            String username = requireText(request.username(), "username", "登录名不能为空");
            if (userRepository.existsByUsername(username)) {
                // 登录名是已明确的唯一键，重复就是写入冲突，不是校验失败。
                throw BusinessException.conflict();
            }

            Position position = Position.STAFF;
            String realName = requireName(request.realName());
            NormalizedIdCard idCard = validateIdCard(request.idCard(), true);
            var duplicate = userRepository.findByIdCard(idCard.value());
            if (duplicate.isPresent()) {
                String message = duplicate.get().isActive() ? "已有此人（仍然在岗）" : "请为其办理复职（已离职）";
                throw new BusinessException("STATE_CONFLICT", 409, message, java.util.Map.of(
                        "idCard", message,
                        "existingUserId", Long.toString(duplicate.get().getId())));
            }
            String email = validateEmail(request.email());
            String mbti = normalizeMbti(request.mbti());
            String phone = validatePhone(request.phone());

            User user = new User(username, realName, position);
            user.setIdCard(idCard.value());
            user.setEmail(email);
            // 生日不是独立写入字段：只由合法身份证号中的出生日期推导。
            user.setBirthday(idCard.birthday());
            user.setPhone(phone);
            user.setMbti(mbti);

            String initialPassword = PasswordPolicy.generateInitial();
            // 明文只交到这里为止：仓储入口负责散列，之后再也读不出来。
            User saved = userRepository.saveWithPassword(user, initialPassword);
            audit.record(actor.id(), AuditAction.USER_CREATE, saved.getId(),
                    AuditSnapshot.empty(), AuditSnapshots.user(saved));
            return new UserDtos.InitialPasswordDelivered(saved.getId(), saved.getUsername(), initialPassword);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 变更人员资料（管理端使用）。
     *
     * <p>矩阵里 {@code user} 的 {@code edit} 对管理员是「完全放行」，其余职位是
     * 「自己」，因此非管理员只能改自己；<b>并且任何人都不能借这个接口给自己或
     * 他人改职位</b> —— 只有管理员可以改职位。
     *
     * <p>留空语义保持既有可空合同：{@code phone}/{@code mbti}/{@code email}
     * 空串清除，字段缺省或 {@code null} 保持；{@code idCard} 不是可空清除字段，
     * 缺省或 {@code null} 保持原值，一旦提供就必须是合法 18 位号码，空白输入
     * 按字段校验失败拒绝。生日不是独立写入字段：随合法身份证号同步推导，
     * 历史空/无效证件不会在普通资料更新时被伪造或清空。
     *
     * @param actor   操作者
     * @param userId  目标用户
     * @param request 变更请求
     * @return 变更后的详情
     */
    public UserDtos.Detail update(UserFact actor, Long userId, UserDtos.UpdateRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.USER_UPDATE, userId, AuditSnapshot.empty());
        try {
            lockUser(userId);
            User target = requireExisting(userId);
            permissions.require(actor, PermissionOperation.edit, PermissionResource.user,
                    ResourceFacts.ownedBy(factOf(target)));

            // 先完成全部校验，再写实体：字段非法或组织兼容性不满足时，不能留下
            // 任何已改到一半的内存状态（事务回滚在测试替身与托管实体下都不够直观）。
            String realName = request.realName() == null
                    ? null : keepOrRequireName(target, request.realName());
            String providedIdCard = request.idCard() == null
                    ? null : request.idCard().strip().toUpperCase(Locale.ROOT);

            // 权限矩阵之外的加严：姓名与身份证号只有管理员能改。矩阵里 user 的 edit
            // 对非管理员是「自己」，若不额外拦一道，本人就能自己改姓名与身份证号。
            // 必须先判这条再查号码占用与号码合法性：否则非管理员换个号码就能用
            // 409/400/403 的差别反推某个身份证号是否已被登记。
            if (actor.role() != Role.ADMIN && changesIdentity(target, realName, providedIdCard)) {
                throw BusinessException.forbidden();
            }

            NormalizedIdCard idCard = request.idCard() == null
                    ? null : validateIdCard(request.idCard(), false);
            String email = request.email() == null ? null : validateEmail(request.email());
            String phone = request.phone() == null ? null : validatePhone(request.phone());
            String mbti = request.mbti() == null ? null : normalizeMbti(request.mbti());

            if (idCard != null && !idCard.value().equals(target.getIdCard())
                    && userRepository.existsByIdCard(idCard.value())) {
                // 一号一人：换成一个已被占用的号码同样是写入冲突。
                throw BusinessException.conflict();
            }

            AuditSnapshot before = AuditSnapshots.user(target);
            failure = failure.withBefore(before);
            if (request.realName() != null) {
                target.setRealName(realName);
            }
            if (idCard != null) {
                boolean idCardChanged = !idCard.value().equals(target.getIdCard());
                target.setIdCard(idCard.value());
                // 换证件后生日同步为新证件中的出生日期；原值回填不改动历史生日，
                // 历史非法/空证件也不在读取时伪造。
                if (idCardChanged) {
                    target.setBirthday(idCard.birthday());
                }
            }
            if (request.email() != null) {
                target.setEmail(email);
            }
            if (request.phone() != null) {
                target.setPhone(phone);
            }
            if (request.mbti() != null) {
                target.setMbti(mbti);
            }
            UserDtos.Detail saved = toDetail(userRepository.save(target));
            audit.record(actor.id(), AuditAction.USER_UPDATE, userId,
                    before, AuditSnapshots.user(target));
            return saved;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 本人变更自己的资料。
     *
     * <p>可改字段比管理端少三样：职位、姓名、身份证号。归属关系不在这里 ——
     * 归属由关系模块负责，改资料不会碰它。
     *
     * @param actor   操作者本人
     * @param request 变更请求
     * @return 变更后的详情
     */
    public UserDtos.Detail updateSelf(UserFact actor, UserDtos.SelfUpdateRequest request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.PROFILE_UPDATE, actor.id(), AuditSnapshot.empty());
        try {
            lockUser(actor.id());
            User target = requireExisting(actor.id());
            permissions.require(actor, PermissionOperation.edit, PermissionResource.user,
                    ResourceFacts.ownedBy(factOf(target)));

            String email = request.email() == null ? null : validateEmail(request.email());
            String phone = request.phone() == null ? null : validatePhone(request.phone());
            String mbti = request.mbti() == null ? null : normalizeMbti(request.mbti());

            AuditSnapshot before = AuditSnapshots.user(target);
            failure = failure.withBefore(before);
            if (request.email() != null) {
                target.setEmail(email);
            }
            if (request.phone() != null) {
                target.setPhone(phone);
            }
            if (request.mbti() != null) {
                target.setMbti(mbti);
            }
            UserDtos.Detail saved = toDetail(userRepository.save(target));
            audit.record(actor.id(), AuditAction.PROFILE_UPDATE, actor.id(),
                    before, AuditSnapshots.user(target));
            return saved;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 办理离职：置 {@code DISABLED}，记录保留，并撤销目标的全部会话。
     *
     * <p>停用后即使还有旧凭据，认证模块也会在每次请求按当前状态拒绝；
     * 这里再显式撤销一次，避免旧凭据在状态生效前继续被重试。
     *
     * <p>离职是一次事务内的完整清理：在用户行锁之后调用组织窄命令，停用该用户的
     * 部门成员关系、物理删除有效团队成员关系、清空其负责的部门/团队负责人引用，
     * 用户、部门、团队记录保留。任一步失败整体回滚，用户状态与全部组织引用回到
     * 办理前。重复离职会再次清理遗留引用，但不会复活已停用关系。
     *
     * @param actor  操作者
     * @param userId 目标用户
     */
    public void disable(UserFact actor, Long userId) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.USER_DISABLE, userId, AuditSnapshot.empty());
        try {
            requireAdministrator(actor);
            organization.disable(actor, userId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 在岗人数。
     *
     * <p>排除 {@code DISABLED}：离职的人不该还算在岗。查询失败时抛错而不是
     * 返回 0 —— 把「查不到」显示成「零人」会让人以为公司没人了。
     *
     * @param actor 操作者
     * @return 在岗人数
     */
    public UserDtos.ActiveCount activeCount(UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.user,
                ResourceFacts.ownedBy(actor));
        return new UserDtos.ActiveCount(userRepository.countByStatus(AccountStatus.ENABLED));
    }

    /**
     * 本人改密：先核验当前口令，再按口令策略收新口令。
     *
     * <p>核验失败与「没有这个人」给同一个答案（401）—— 两句话不一样，就等于
     * 告诉对方这个登录名在不在。
     *
     * <p>改密成功后撤销该用户的全部会话：旧凭据不该在旧口令已失效后继续
     * 通行。当前这次请求的响应仍会正常返回；客户端据此清除本机登录态。
     *
     * @param actor           操作者本人
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     */
    public void changeOwnPassword(UserFact actor, String currentPassword, String newPassword) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.OWN_PASSWORD_CHANGE,
                actor.id(), AuditSnapshot.empty());
        try {
            lockUser(actor.id());
            User target = requireExisting(actor.id());
            if (!passwordMatches(target, currentPassword)) {
                throw ApiErrors.unauthenticated();
            }
            PasswordPolicy.requireAcceptable(newPassword);
            // 不经手散列：明文只交给仓储的入口。
            userRepository.saveWithPassword(target, newPassword);
            sessions.revokeAllOf(target.getId());
            // 口令没有可读的新状态：after 为空，按触发式操作记录。
            audit.record(actor.id(), AuditAction.OWN_PASSWORD_CHANGE, actor.id(),
                    AuditSnapshots.user(target), AuditSnapshot.empty());
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 管理员重置他人口令：新口令在本次响应里交付一次，之后读不出来。
     *
     * @param actor        操作者
     * @param targetUserId 目标用户
     * @return 一次性交付的新口令
     */
    public UserDtos.InitialPasswordDelivered resetPassword(UserFact actor, Long targetUserId) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.USER_PASSWORD_RESET,
                targetUserId, AuditSnapshot.empty());
        try {
            requireAdministrator(actor);
            lockUser(targetUserId);
            User target = requireExisting(targetUserId);

            String newPassword = PasswordPolicy.generateInitial();
            userRepository.saveWithPassword(target, newPassword);
            // 管理员接管账号后，旧口令留下的会话没有理由继续通行。
            sessions.revokeAllOf(target.getId());
            // 口令没有可读的新状态：after 为空，按触发式操作记录。
            audit.record(actor.id(), AuditAction.USER_PASSWORD_RESET, target.getId(),
                    AuditSnapshots.user(target), AuditSnapshot.empty());
            return new UserDtos.InitialPasswordDelivered(target.getId(), target.getUsername(), newPassword);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 人员新增与离职限管理员 —— 本模块自己的限制，不随矩阵放宽。
     *
     * @param actor 操作者
     */
    private static void requireAdministrator(UserFact actor) {
        if (actor.role() != Role.ADMIN) {
            throw BusinessException.forbidden();
        }
    }

    private static UserFact factOf(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }

    private boolean passwordMatches(User user, String rawPassword) {
        try {
            return userRepository.passwordMatches(user, rawPassword);
        } catch (RuntimeException rejected) {
            return false;
        }
    }

    /**
     * 在读取目标前先取用户行锁；不存在用户时 port 按空锁处理，仍由后面的
     * {@link #requireExisting(Long)} 做 404 判断，不用锁结果推断存在性。
     */
    private void lockUser(Long userId) {
        if (userId == null) {
            throw BusinessException.invalid("userId", "用户标识不能为空");
        }
        lifecycleLock.lock(userId);
    }

    private User requireExisting(Long userId) {
        if (userId == null) {
            throw BusinessException.invalid("userId", "用户标识不能为空");
        }
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiErrors.notFound("目标用户不存在"));
    }

    /**
     * 把关键词中的 LIKE 元字符转成字面量。
     *
     * <p>查询固定使用 {@code escape '!'}。先转义转义符本身，再转义 {@code %} 与
     * {@code _}，避免二次替换把刚加上的转义符再转一遍。关键词不含这些字符时原样返回。
     */
    private static String escapeLike(String keyword) {
        return keyword.replace("!", "!!")
                .replace("%", "!%")
                .replace("_", "!_");
    }

    /**
     * 解析状态筛选。缺省/空白保持既有语义为 ENABLED；ALL 表示两种状态同查。
     */
    private static StatusFilter parseStatusFilter(String status) {
        if (status == null || status.isBlank()) {
            return new StatusFilter(false, AccountStatus.ENABLED);
        }
        String normalized = status.trim().toUpperCase(Locale.ROOT);
        if ("ALL".equals(normalized)) {
            return new StatusFilter(true, AccountStatus.ENABLED);
        }
        try {
            return new StatusFilter(false, AccountStatus.valueOf(normalized));
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("status",
                    "在岗状态取值非法，允许 ENABLED、DISABLED 或 ALL");
        }
    }

    private record StatusFilter(boolean allStatuses, AccountStatus status) {
    }



    private static String requireText(String value, String field, String reason) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid(field, reason);
        }
        return value.trim();
    }

    /**
     * 校验姓名：必填；trim 后 1–32 个 Unicode 代码点，且只允许汉字与间隔号。
     *
     * <p>长度用 {@link String#codePointCount(int, int)}，与前端 runes、JSON
     * Schema 的字符口径一致。字母、数字、空格、连字符、撇号、emoji、换行、
     * 控制字符一律拒绝。原始首尾的换行/制表符必须先拒绝，不能靠 trim 吞掉后
     * 再当作合法姓名。
     */
    /**
     * 修改资料时的姓名处理：与目标当前姓名一致视为「未修改」，跳过字符集校验。
     *
     * <p>新规则收紧前录入的姓名（如含字母、空格或连字符）可能在当前规则下非法。
     * 管理员只改手机号、邮箱等无关字段时，表单会回填原姓名；若仍按新规则校验，
     * 存量人员将无法保存任何资料修改。这里保留原值，只有真正改写姓名时才走
     * {@link #requireName(String)}。
     */
    private static String keepOrRequireName(User target, String value) {
        String trimmed = value.strip();
        if (trimmed.equals(target.getRealName())) {
            return target.getRealName();
        }
        return requireName(value);
    }

    private static String requireName(String value) {
        if (value == null || value.isBlank()) {
            throw BusinessException.invalid("realName", "姓名不能为空");
        }
        for (int i = 0; i < value.length(); ) {
            int codePoint = value.codePointAt(i);
            if (Character.isISOControl(codePoint) || codePoint == 0x2028 || codePoint == 0x2029) {
                throw BusinessException.invalid("realName",
                        "姓名不能包含数字、表情或控制字符");
            }
            i += Character.charCount(codePoint);
        }
        String trimmed = value.strip();
        if (trimmed.isEmpty()) {
            throw BusinessException.invalid("realName", "姓名不能为空");
        }
        if (trimmed.codePointCount(0, trimmed.length()) > MAX_NAME_CODE_POINTS) {
            throw BusinessException.invalid("realName", "姓名最多 32 个字符");
        }
        if (!NAME_PATTERN.matcher(trimmed).matches()) {
            throw BusinessException.invalid("realName",
                    "姓名只能包含汉字和·，不能包含字母、数字、空格、表情或控制字符");
        }
        return trimmed;
    }

    /**
     * 校验身份证号：18 位、出生日期有效且 GB 11643 校验位正确。
     *
     * <p>创建时必填；更新时 {@code null} 表示保持旧值，但空白不是「清除」——
     * 一旦提供就必须是合法号码。末位小写 {@code x} 归一为大写。出生日期限定在
     * 1900-01-01 至业务当天。历史数据不因读取而被伪造：本方法只在写入时使用。
     */
    private NormalizedIdCard validateIdCard(String idCard, boolean required) {
        if (idCard == null) {
            if (required) {
                throw BusinessException.invalid("idCard", "身份证号不能为空");
            }
            return null;
        }
        String trimmed = idCard.strip().toUpperCase(Locale.ROOT);
        if (trimmed.isEmpty()) {
            throw BusinessException.invalid("idCard",
                    required ? "身份证号不能为空" : "身份证号不能清空");
        }
        if (!ID_CARD_PATTERN.matcher(trimmed).matches()) {
            throw BusinessException.invalid("idCard", "身份证号需为 18 位，前 17 位为数字，末位为数字或 X");
        }

        LocalDate birthday;
        try {
            birthday = LocalDate.of(
                    Integer.parseInt(trimmed.substring(6, 10)),
                    Integer.parseInt(trimmed.substring(10, 12)),
                    Integer.parseInt(trimmed.substring(12, 14)));
        } catch (java.time.DateTimeException ex) {
            throw BusinessException.invalid("idCard", "身份证号中的出生日期无效");
        }
        if (birthday.isBefore(MIN_BIRTHDAY) || birthday.isAfter(businessDate.today())) {
            throw BusinessException.invalid("idCard", "身份证号中的出生日期无效");
        }

        int sum = 0;
        for (int i = 0; i < ID_CARD_WEIGHTS.length; i++) {
            sum += Character.digit(trimmed.charAt(i), 10) * ID_CARD_WEIGHTS[i];
        }
        if (trimmed.charAt(17) != ID_CARD_CHECK_CODES.charAt(sum % 11)) {
            throw BusinessException.invalid("idCard", "身份证号校验位不正确");
        }
        return new NormalizedIdCard(trimmed, birthday);
    }

    /** 写入时使用的规范化身份证号及其推导生日。 */
    private record NormalizedIdCard(String value, LocalDate birthday) {
    }

    /**
     * 校验邮箱：空串/纯空白按未填写处理；非空时须符合单个 @ 的地址形状。
     *
     * <p>不做投递验证，也不拆分本地段与域名段的细规则；只挡住明显不是邮箱的输入。
     */
    private static String validateEmail(String email) {
        if (email == null) {
            return null;
        }
        String trimmed = email.trim();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (trimmed.length() > MAX_EMAIL_LENGTH || !EMAIL_PATTERN.matcher(trimmed).matches()) {
            throw BusinessException.invalid("email", "邮箱格式非法");
        }
        return trimmed;
    }

    /**
     * 请求是否改动了「仅管理员可改」的两个字段：姓名、身份证号。
     *
     * <p>身份证号在完整校验之前先按 trim/大写归一比较，确保非管理员的改号尝试
     * 一律得到 403，不会因为号码是否合法、是否被占用而暴露差异。把原值原样
     * 回填不算改；清空（空串 → null）算改。
     */
    private static boolean changesIdentity(User target, String realName, String providedIdCard) {
        if (realName != null && !realName.equals(target.getRealName())) {
            return true;
        }
        if (providedIdCard == null) {
            return false;
        }
        String current = target.getIdCard() == null
                ? null : target.getIdCard().strip().toUpperCase(Locale.ROOT);
        return !providedIdCard.equals(current);
    }

    /**
     * 归一化 MBTI。
     *
     * <p>空串按「未填写」处理；非空时先去除首尾空白并转成大写，再要求它属于
     * 十六型集合。只检查「四个大写字母」会把 {@code ABCD}、{@code EEEE} 放过去，
     * 因此这里以闭集判定，不依赖前端选择器。
     */
    private static String normalizeMbti(String mbti) {
        if (mbti == null || mbti.isBlank()) {
            return null;
        }
        String normalized = mbti.trim().toUpperCase(Locale.ROOT);
        if (!MBTI_TYPES.contains(normalized)) {
            throw BusinessException.invalid("mbti", "MBTI 需为十六型之一");
        }
        return normalized;
    }

    /**
     * 校验中国大陆手机号。
     *
     * <p>创建、管理员修改与本人修改共用一个口径：先 trim；trim 后为空表示
     * 未填写/清除，否则必须是 11 位 ASCII 号码，1 开头且第二位为 3–9。
     * 不做整数转换，也不接受国际区号或其他书写格式。
     */
    private static String validatePhone(String phone) {
        if (phone == null) {
            return null;
        }
        String trimmed = phone.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        if (!PHONE_PATTERN.matcher(trimmed).matches()) {
            throw BusinessException.invalid("phone",
                    "手机号需为 11 位中国大陆号码，1 开头且第二位为 3–9");
        }
        return trimmed;
    }

    /** 只保存字段名，不保存字段值；避免把电话、邮箱或证件号写进详情。 */
    private static String changedFields(UserDtos.UpdateRequest request) {
        if (request == null) {
            return "";
        }
        java.util.List<String> fields = new java.util.ArrayList<>();
        if (request.realName() != null) fields.add("realName");
        if (request.idCard() != null) fields.add("idCard");
        if (request.email() != null) fields.add("email");
        if (request.phone() != null) fields.add("phone");
        if (request.mbti() != null) fields.add("mbti");
        return String.join(",", fields);
    }

    /** 本人可改字段名集合（邮箱、电话、MBTI）；同样只记录字段名。 */
    private static String changedFields(UserDtos.SelfUpdateRequest request) {
        if (request == null) {
            return "";
        }
        java.util.List<String> fields = new java.util.ArrayList<>();
        if (request.email() != null) fields.add("email");
        if (request.phone() != null) fields.add("phone");
        if (request.mbti() != null) fields.add("mbti");
        return String.join(",", fields);
    }

    private static UserDtos.Summary toSummary(UserListRow user) {
        return new UserDtos.Summary(
                user.id(),
                user.username(),
                user.realName(),
                user.position() == null ? null : user.position().label(),
                user.phone(),
                user.mbti(),
                user.status().name(),
                AvatarObjectKeys.url(user.id(), user.avatarObjectKey()), user.departmentId(), user.teamId());
    }

    private UserDtos.Detail toDetail(User user) {
        return toDetail(user, affiliationFacts.find(user.getId()));
    }

    private UserDtos.Detail toDetail(User user, UserAffiliationFacts.Affiliations affiliations) {
        if(!user.isActive()) affiliations=UserAffiliationFacts.Affiliations.empty();
        return new UserDtos.Detail(
                user.getId(),
                user.getUsername(),
                user.getRealName(),
                user.getIdCard(),
                user.getEmail(),
                user.getBirthday(),
                user.getPosition() == null ? null : user.getPosition().label(),
                user.getPhone(),
                user.getMbti(),
                user.getStatus().name(),
                affiliations.departments().isEmpty() ? null : affiliations.departments().get(0),
                affiliations.teams().isEmpty() ? null : affiliations.teams().get(0),
                AvatarObjectKeys.url(user.getId(), user.getAvatarObjectKey()),
                user.getCreatedAt(),
                user.getUpdatedAt(),
                employmentDays(user),
                EmploymentDuration.label(user.getCreatedAt(), businessDate.today(), businessDate.zone()));
    }

    /**
     * 在职天数：账号创建时刻的东八区业务日历日到今天（同一业务时区）的
     * 自然日差，同日为 0，不为负。纯派生值，不落库，随每次读取实时计算。
     */
    private long employmentDays(User user) {
        return employmentDays(user.getCreatedAt(), businessDate.today(), businessDate.zone());
    }

    /**
     * 纯函数形式：创建时刻先按业务时区落到日历日，再与业务当天做自然日差。
     *
     * <p>公开只为让口径可被独立验证；业务读写仍只经 {@link UserDtos.Detail}。
     */
    public static long employmentDays(Instant createdAt, LocalDate today, ZoneId zone) {
        if (createdAt == null) {
            return 0L;
        }
        long days = ChronoUnit.DAYS.between(createdAt.atZone(zone).toLocalDate(), today);
        return Math.max(0L, days);
    }

    private static final Logger log = LoggerFactory.getLogger(UserOperations.class);

    /**
     * 部署期引导管理员写入：配置校验、空库判定、口令策略与唯一写入入口。
     *
     * <p>由 {@code BootstrapAdminRunner} 的启动编排与 {@code UserService.bootstrapAdmin}
     * 公共事务入口调用；日志顺序、幂等行为与失败效果保持原 Runner 语义。
     *
     * @param username 标准化后的登录名（可能为空串，表示未配置）
     * @param password 部署配置口令原文
     * @param realName 标准化后的姓名
     */
    public void bootstrapAdmin(String username, String password, String realName) {
        boolean configured = !username.isEmpty() || !password.isEmpty();
        if (!configured) {
            log.warn("未配置引导管理员（pandora.bootstrap-admin.username/password）。"
                    + "空库时将没有第一个可登录账号。");
            return;
        }
        if (username.isEmpty() || password.isEmpty()) {
            throw new IllegalStateException(
                    "引导管理员配置不完整：username 与 password 必须同时提供");
        }
        if (userRepository.count() > 0) {
            return;
        }
        try {
            PasswordPolicy.requireAcceptable(password);
        } catch (BusinessException invalid) {
            // 不把配置里的口令写进异常或日志。
            throw new IllegalStateException("引导管理员口令不符合口令策略");
        }

        User admin = new User(username, realName, Position.ADMIN);
        // 明文经仓储的唯一入口散列；引导口令不打印、不写入日志。
        userRepository.saveWithPassword(admin, password);
        log.info("已按部署配置建立引导管理员：{}", username);
    }
}
