package com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.repositories.shared.LogicalRepository;
import com.pandora.server.requests.UserListRow;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import jakarta.persistence.EntityManager;
import jakarta.persistence.criteria.CriteriaBuilder;
import jakarta.persistence.criteria.CriteriaQuery;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;

/**
 * 用户表的数据访问。登录名的唯一检索、分页取数与在岗计数都在这里。
 *
 * <h2>口令的唯一入口</h2>
 *
 * <p>规格把口令散列的入口定在仓储层，因此本接口承担一项普通仓储没有的
 * 职责：<b>明文 → 带盐散列</b>，并且是全系统唯一一处。
 * {@link #saveWithPassword} 与 {@link #passwordMatches} 是密码写入与比对的
 * 全部入口，服务层传进来的一律是明文：
 *
 * <ul>
 *   <li>服务层<b>不</b>自行散列，因此不可能出现「先散列一次、仓储再散列
 *       一次」的双重散列；</li>
 *   <li>人员建立、引导创建、本人改密、管理员重置四条写入路径都走同一个
 *       方法，改散列算法或工作因子只改这一个文件。</li>
 * </ul>
 */
public interface UserRepository extends LogicalRepository<User, Long> {

    /**
     * 口令散列器：带盐、工作因子可调的自适应算法。
     *
     * <p>用 BCrypt、工作因子 12。工作因子与盐都随散列值一起存储，
     * 因此提高工作因子后，凭用户下一次成功登录提供的密码即可重新散列 ——
     * 见 {@link #passwordNeedsUpgrade}。
     *
     * <p>本字段是接口常量（接口字段隐式 public static final），
     * 属于实现细节：<b>调用方请用下面的方法，不要直接用它</b>。
     */
    BCryptPasswordEncoder PASSWORD_ENCODER = new BCryptPasswordEncoder(12);

    /**
     * 按登录名检索。登录名有唯一约束，故最多一条。
     *
     * @param username 登录名
     */
    Optional<User> findByUsername(String username);

    /**
     * 按登录名判断存在性。
     *
     * <p>只供服务端内部路径使用。<b>不得</b>把它接到任何对外接口上 ——
     * 对外能问出「这个账号存不存在」就等于泄露账号存在性。
     */
    boolean existsByUsername(String username);

    /**
     * 身份证号是否已被占用（一号一人）。
     *
     * <p>写入前用它把「重复号码」映射成 {@code CONFLICT}，与登录名的口径一致：
     * 唯一键冲突是写入冲突，不是字段校验失败。数据库的
     * {@code uk_app_user_id_card} 只兜并发下的最后一道。
     *
     * @param idCard 已规范化（大写）的 18 位号码
     * @return 是否已存在
     */
    boolean existsByIdCard(String idCard);

    Optional<User> findByIdCard(String idCard);

    List<User> findByDepartmentIdOrderByIdAsc(Integer departmentId);

    /** Scalar current facts; avoids a pre-lock User entity snapshot in membership checks. */
    @Query("select u.teamId from User u, Team t, Department d where u.id=:userId "
            + "and u.teamId=t.teamId and u.departmentId=d.deptId and t.deptId=d.deptId "
            + "and d.deptId=:departmentId and u.status=com.pandora.server.schema.AccountStatus.ENABLED "
            + "and d.status=com.pandora.server.schema.RecordStatus.ENABLED "
            + "and t.status=com.pandora.server.schema.RecordStatus.ENABLED")
    Optional<Integer> effectiveTeamIdInDepartment(@Param("userId") Long userId,
            @Param("departmentId") Integer departmentId);

    List<User> findByTeamIdOrderByIdAsc(Integer teamId);

    /** 按有效事实投影；历史失效引用不隐藏人员，也不在读取时写回。 */
    @Query("select new com.pandora.server.requests.UserListRow(u.id,u.username,u.realName,u.position,u.phone,u.mbti,u.status,u.avatarObjectKey, "
            + "case when exists(select d.deptId from Department d where d.deptId=u.departmentId and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.departmentId else null end, "
            + "case when exists(select t.teamId from Team t, Department d where t.teamId=u.teamId and t.deptId=u.departmentId and d.deptId=t.deptId and t.status=com.pandora.server.schema.RecordStatus.ENABLED and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.teamId else null end) from User u "
            + "where u.status = com.pandora.server.schema.AccountStatus.ENABLED "
            + "and (:departmentId is null or (u.departmentId = :departmentId and exists(select d.deptId from Department d where d.deptId=u.departmentId and d.status=com.pandora.server.schema.RecordStatus.ENABLED))) "
            + "and (:teamId is null or (u.teamId = :teamId and exists(select t.teamId from Team t, Department d where t.teamId=u.teamId and t.deptId=u.departmentId and d.deptId=t.deptId and t.status=com.pandora.server.schema.RecordStatus.ENABLED and d.status=com.pandora.server.schema.RecordStatus.ENABLED))) "
            + "and (:pool = false or not exists(select d.deptId from Department d where d.deptId=u.departmentId and d.status=com.pandora.server.schema.RecordStatus.ENABLED)) "
            + "and u.position not in (com.pandora.server.schema.Position.ADMIN, com.pandora.server.schema.Position.FOUNDER) "
            + "and (:keyword='' or lower(u.realName) like lower(concat('%',:keyword,'%')) escape '!' or lower(u.username) like lower(concat('%',:keyword,'%')) escape '!' or lower(coalesce(u.phone,'')) like lower(concat('%',:keyword,'%')) escape '!')")
    Page<UserListRow> findOrganizationMembers(@Param("departmentId") Integer departmentId,
            @Param("teamId") Integer teamId, @Param("pool") boolean pool,
            @Param("keyword") String keyword, Pageable pageable);

    /**
     * 对仍存在的用户行取数据库写锁。
     *
     * <p>无实际字段变化的 UPDATE 在 MySQL/InnoDB 上锁住目标行，在 SQLite 上取得
     * 数据库写锁；锁由调用方事务持有到提交或回滚。不存在时影响 0 行，不创建用户，
     * 也不把存在性暴露给调用方。
     *
     * @param id 用户标识
     * @return 影响行数；0 表示不存在
     */
    @Modifying(flushAutomatically = true)
    @Query("update User u set u.status = u.status where u.id = :id")
    int lockById(@Param("id") long id);

    /**
     * 按在职状态分页取人。
     *
     * <p>排序由调用方给定，且必须以唯一键（主键）兜底，见
     * {@code standard--api-read-pattern} 的「过滤与排序稳定可复现」。
     *
     * @param status   在职状态
     * @param pageable 分页与排序
     */
    Page<User> findByStatus(AccountStatus status, Pageable pageable);

    @Query("""
            select new com.pandora.server.requests.UserListRow(u.id, u.username, u.realName, u.position, u.phone, u.mbti, u.status, u.avatarObjectKey,
                case when u.status=com.pandora.server.schema.AccountStatus.ENABLED and exists(select d.deptId from Department d where d.deptId=u.departmentId and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.departmentId else null end,
                case when u.status=com.pandora.server.schema.AccountStatus.ENABLED and exists(select t.teamId from Team t, Department d where t.teamId=u.teamId and t.deptId=u.departmentId and d.deptId=t.deptId and t.status=com.pandora.server.schema.RecordStatus.ENABLED and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.teamId else null end)
            from User u where u.status = :status and (
            locate(lower(:keyword), lower(u.username)) > 0 or
            locate(lower(:keyword), lower(u.realName)) > 0 or
            locate(lower(:keyword), lower(coalesce(u.phone, ''))) > 0)
            """)
    Page<UserListRow> searchByStatus(@Param("status") AccountStatus status,
                              @Param("keyword") String keyword,
                              Pageable pageable);

    /**
     * 按状态过滤与内容关键词分页取人，直接返回摘要投影。
     *
     * <p>{@code allStatuses=true} 表示 `ENABLED` 与 `DISABLED` 都纳入同一结果集；
     * 否则只取 {@code status}。两种状态共用同一条查询、同一个关键词谓词、同一个
     * ID 稳定排序与同一个 count 查询，不在客户端先分组再拼接。
     *
     * <p>关键词只匹配姓名、登录名与电话号码；三个字段之间是 OR，与状态是 AND。
     * 调用方传入的 {@code keyword} 必须已经按字面转义（{@code !} 为 LIKE 的转义符），
     * 空串表示不限制内容。投影只取摘要字段，密码散列、认证信息等未声明字段不参与。
     *
     * <p>显式 count 查询与内容条件保持同一口径，保证分页 {@code total} 是最终集合的
     * 数量，而不是某个字段的命中次数。单表读取且以主键稳定排序，结果天然按
     * {@code userId} 唯一。
     *
     * @param allStatuses 是否同时包含两种状态
     * @param status      具体状态；{@code allStatuses=true} 时不参与过滤
     * @param keyword     已转义的关键词；空串表示不限制
     * @param pageable    分页与排序
     */
    @Query(value = """
            select distinct new com.pandora.server.requests.UserListRow(
                u.id, u.username, u.realName, u.position, u.phone, u.mbti, u.status, u.avatarObjectKey,
                case when u.status=com.pandora.server.schema.AccountStatus.ENABLED and exists(select d.deptId from Department d where d.deptId=u.departmentId and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.departmentId else null end,
                case when u.status=com.pandora.server.schema.AccountStatus.ENABLED and exists(select t.teamId from Team t, Department d where t.teamId=u.teamId and t.deptId=u.departmentId and d.deptId=t.deptId and t.status=com.pandora.server.schema.RecordStatus.ENABLED and d.status=com.pandora.server.schema.RecordStatus.ENABLED) then u.teamId else null end)
            from User u
            where (:allStatuses = true or u.status = :status)
              and (:keyword = '' or
                   lower(u.realName) like lower(concat('%', :keyword, '%')) escape '!'
                   or lower(u.username) like lower(concat('%', :keyword, '%')) escape '!'
                   or lower(coalesce(u.phone, '')) like lower(concat('%', :keyword, '%')) escape '!')
            """,
            countQuery = """
            select count(u) from User u
            where (:allStatuses = true or u.status = :status)
              and (:keyword = '' or
                   lower(u.realName) like lower(concat('%', :keyword, '%')) escape '!'
                   or lower(u.username) like lower(concat('%', :keyword, '%')) escape '!'
                   or lower(coalesce(u.phone, '')) like lower(concat('%', :keyword, '%')) escape '!')
            """)
    Page<UserListRow> findByStatusFilterAndKeyword(@Param("allStatuses") boolean allStatuses,
                                                   @Param("status") AccountStatus status,
                                                   @Param("keyword") String keyword,
                                                   Pageable pageable);

    /**
     * 按标识批量读取在职用户。用户姓名等跨模块只读事实由此取得，
     * 离职用户不返回 —— 姓名接口只服务有效用户。
     *
     * @param ids    用户标识集合
     * @param status 在职状态
     */
    List<User> findByIdInAndStatus(Collection<Long> ids, AccountStatus status);

    /**
     * 按职位取人。权限判定的「下级」依职位层级判定，故需要这一条。
     *
     * @param position 职位名
     */
    List<User> findByPosition(Position position);

    /**
     * 按在职状态计数。在岗人数用它。
     *
     * @param status 在职状态
     */
    long countByStatus(AccountStatus status);

    /**
     * <b>口令写入的唯一入口。</b>把明文散列后写库。
     *
     * <p>调用方传入的必须是**明文**。方法内部完成散列 ——
     * 服务层任何一处自行散列都属于绕开本入口。
     *
     * @param user        目标用户
     * @param rawPassword 明文口令
     * @return 持久化后的用户
     * @throws IllegalArgumentException 明文为空
     */
    default User saveWithPassword(User user, String rawPassword) {
        user.setPasswordHash(encodePassword(rawPassword));
        return save(user);
    }

    /**
     * 口令到带盐散列的唯一转换入口。
     *
     * <p>登录升级在数据库事务外调用本方法先行计算新散列，再到短写事务内按条件更新；
     * 人员建立、引导创建、本人改密、管理员重置仍经 {@link #saveWithPassword} 走同一入口。
     *
     * @param rawPassword 明文口令
     * @return 带盐散列
     * @throws IllegalArgumentException 明文为空
     */
    default String encodePassword(String rawPassword) {
        if (rawPassword == null || rawPassword.isEmpty()) {
            throw new IllegalArgumentException("口令不能为空");
        }
        return PASSWORD_ENCODER.encode(rawPassword);
    }

    /**
     * 以存储的散列做不可逆比对。
     *
     * <p>明文不进日志、不进异常信息、不回参，比对完即从栈上消失。
     *
     * @param user        目标用户
     * @param rawPassword 待比对的明文口令
     * @return 是否匹配
     */
    default boolean passwordMatches(User user, String rawPassword) {
        String stored = user == null ? null : user.getPasswordHash();
        if (stored == null || rawPassword == null) {
            return false;
        }
        return PASSWORD_ENCODER.matches(rawPassword, stored);
    }

    /**
     * 存储的散列是否低于当前参数，需要重新散列。
     *
     * <p>登录成功且本方法为真时，用**本次登录提供的明文**按当前参数重算 ——
     * 这是除这次登录以外唯一能重新散列的时机，因为系统不保存明文。
     *
     * @param user 目标用户
     */
    default boolean passwordNeedsUpgrade(User user) {
        String stored = user == null ? null : user.getPasswordHash();
        return stored == null || PASSWORD_ENCODER.upgradeEncoding(stored);
    }

    /**
     * 对<b>不存在的账号</b>做一次等价的散列比对。
     *
     * <p>用途只有一个：抹平「账号不存在」与「口令错误」的可观测耗时差。
     * 若账号不存在就直接返回失败，那条路径会快上两三个数量级（没有
     * BCrypt 可比），任何人都能用响应时间把账号枚举一遍 —— 统一文案挡得住
     * 报文，挡不住时钟。
     *
     * <p>比对对象是一个进程启动后随机生成、随即散列的固定值，
     * 没有任何账号的口令能匹配它。
     *
     * @param rawPassword 待比对的明文口令
     * @return 恒为 {@code false}
     */
    default boolean passwordMatchesUnknown(String rawPassword) {
        PASSWORD_ENCODER.matches(rawPassword == null ? "" : rawPassword, DummyHash.HASH);
        return false;
    }

    /**
     * id/position 的标量身份投影：内嵌于本仓储接口，不另拆 DTO 文件。
     *
     * <p>由 {@link #findFreshIdentity} 从 JPQL 标量行装配，绕过一级实体缓存。
     */
    record ScalarRecord(Long id, Position position) {
    }

    /**
     * 标量身份投影当前读：只取标识与职位，绕过持久化上下文里可能仍存活的
     * 旧 {@code User} entity 快照（一级缓存可能返回锁前快照）。
     *
     * <p>EntityManager 标量查询原语收拢到本仓储；在取得用户行锁后复核
     * 创建人/操作者等场景使用，不能用 {@code findById} 的重复调用代替。
     *
     * @param id     用户标识
     * @param status 期望的账号状态（当前读复核只认在岗）
     */
    @Query("select u.id, u.position from User u where u.id = :id and u.status = :status")
    List<Object[]> findFreshScalar(@Param("id") long id, @Param("status") AccountStatus status);

    @Query("select u.id, u.position from User u where u.id in :ids and u.status = :status")
    List<Object[]> findFreshScalarRows(@Param("ids") Collection<Long> ids,
                                       @Param("status") AccountStatus status);

    default List<ScalarRecord> findFreshScalars(Collection<Long> ids, AccountStatus status) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        List<Long> ordered = new ArrayList<>(new java.util.LinkedHashSet<>(ids));
        List<ScalarRecord> result = new ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            List<Long> chunk = ordered.subList(start, Math.min(start + 500, ordered.size()));
            for (Object[] row : findFreshScalarRows(chunk, status)) {
                result.add(new ScalarRecord((Long) row[0], (Position) row[1]));
            }
        }
        return result;
    }

    /** 将标量行装配为内嵌投影；查询字段与状态过滤由 {@link #findFreshScalar} 承担。 */
    default Optional<ScalarRecord> findFreshIdentity(long id, AccountStatus status) {
        List<Object[]> rows = findFreshScalar(id, status);
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Object[] row = rows.get(0);
        return Optional.of(new ScalarRecord((Long) row[0], (Position) row[1]));
    }

    /**
     * 登录短写事务的当前事实投影：账号存在、启用状态、职位与当前存储散列。
     *
     * <p>由 JPQL 标量查询直接读数据库，绕过持久化上下文中可能仍存活的锁前实体快照。
     */
    record FreshLoginFacts(long id, Position position, AccountStatus status, String passwordHash) {
    }

    /** 登录当前事实的标量当前读；不使用实体查询，避免一级缓存返回旧快照。 */
    @Query("select u.id, u.position, u.status, u.passwordHash from User u where u.id = :userId")
    List<Object[]> findFreshLoginFactRows(@Param("userId") long userId);

    /** 将登录当前事实标量行装配为内嵌投影。 */
    default Optional<FreshLoginFacts> findFreshLoginFacts(long userId) {
        List<Object[]> rows = findFreshLoginFactRows(userId);
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Object[] row = rows.get(0);
        return Optional.of(new FreshLoginFacts((Long) row[0], (Position) row[1],
                (AccountStatus) row[2], (String) row[3]));
    }

    /**
     * 仅当当前存储散列仍等于本次已验证散列时，条件式替换散列并更新时间。
     *
     * <p>登录升级使用；并发改密/重置使期望散列失效时影响 0 行，调用方不得用分离实体
     * merge 覆盖并发资料或新口令。
     */
    @Modifying(flushAutomatically = true)
    @Query("update User u set u.passwordHash = :newHash, u.updatedAt = :updatedAt "
            + "where u.id = :userId and u.passwordHash = :expectedHash")
    int replacePasswordHashIfCurrent(@Param("userId") long userId,
                                     @Param("expectedHash") String expectedHash,
                                     @Param("newHash") String newHash,
                                     @Param("updatedAt") Instant updatedAt);

    /**
     * 用户表动态条件查询。
     *
     * <p>查询只读、以 EntityManager Criteria 构造，分页 items 与 count 共用同一组
     * 谓词和排序兜底。它属于 {@code app_user} 表访问，按“一表一仓储文件”要求
     * 作为本仓储的 public 嵌套实现保留，不另立无对应表的业务查询文件。
     */
    @Repository
    class UserTableQuery {
        public record Filter(String keyword, String realName, String username, String phone,
                             Set<Position> positions, Set<AccountStatus> statuses,
                             String sortBy, boolean descending,
                             Integer departmentId, Integer teamId, boolean pool) { }

        private final EntityManager entityManager;

        public UserTableQuery(EntityManager entityManager) {
            this.entityManager = entityManager;
        }

        public Page<UserListRow> find(Filter filter, Pageable page) {
            return find(filter, page, false);
        }

        public Page<UserListRow> findOrganizationMembers(Filter filter, Pageable page) {
            return find(filter, page, true);
        }

        private Page<UserListRow> find(Filter filter, Pageable page, boolean organizationMembers) {
            CriteriaBuilder cb = entityManager.getCriteriaBuilder();
            CriteriaQuery<UserListRow> query = cb.createQuery(UserListRow.class);
            Root<User> user = query.from(User.class);

            Subquery<Integer> department = query.subquery(Integer.class);
            Root<Department> d = department.from(Department.class);
            department.select(d.get("deptId")).where(cb.equal(d.get("deptId"), user.get("departmentId")),
                    cb.equal(d.get("status"), RecordStatus.ENABLED));
            Subquery<Integer> team = query.subquery(Integer.class);
            Root<Team> t = team.from(Team.class);
            Root<Department> td = team.from(Department.class);
            team.select(t.get("teamId")).where(cb.equal(t.get("teamId"), user.get("teamId")),
                    cb.equal(t.get("deptId"), user.get("departmentId")),
                    cb.equal(td.get("deptId"), t.get("deptId")),
                    cb.equal(t.get("status"), RecordStatus.ENABLED),
                    cb.equal(td.get("status"), RecordStatus.ENABLED));
            Predicate enabled = cb.equal(user.get("status"), AccountStatus.ENABLED);
            Expression<Integer> departmentId = cb.<Integer>selectCase()
                    .when(cb.and(enabled, cb.exists(department)), user.get("departmentId"))
                    .otherwise(cb.nullLiteral(Integer.class));
            Expression<Integer> teamId = cb.<Integer>selectCase()
                    .when(cb.and(enabled, cb.exists(team)), user.get("teamId"))
                    .otherwise(cb.nullLiteral(Integer.class));
            query.select(cb.construct(UserListRow.class, user.get("id"), user.get("username"),
                    user.get("realName"), user.get("position"), user.get("phone"), user.get("mbti"),
                    user.get("status"), user.get("avatarObjectKey"), departmentId, teamId));
            query.where(predicates(cb, query, user, filter, organizationMembers));
            Expression<?> order = orderExpression(cb, user, filter.sortBy());
            var primary = filter.descending() ? cb.desc(order) : cb.asc(order);
            if ("userId".equals(filter.sortBy())) query.orderBy(primary);
            else query.orderBy(primary, cb.asc(user.get("id")));

            CriteriaQuery<Long> count = cb.createQuery(Long.class);
            Root<User> counted = count.from(User.class);
            count.select(cb.count(counted)).where(predicates(cb, count, counted, filter, organizationMembers));
            long total = entityManager.createQuery(count).getSingleResult();
            List<UserListRow> rows = entityManager.createQuery(query)
                    .setFirstResult(Math.toIntExact(page.getOffset())).setMaxResults(page.getPageSize())
                    .getResultList();
            return new PageImpl<>(rows, page, total);
        }

        private static Predicate[] predicates(CriteriaBuilder cb, CriteriaQuery<?> query, Root<User> user,
                                               Filter filter, boolean organizationMembers) {
            List<Predicate> result = new ArrayList<>();
            if (!filter.statuses().isEmpty()) result.add(user.get("status").in(filter.statuses()));
            if (!filter.positions().isEmpty()) result.add(user.get("position").in(filter.positions()));
            if (!filter.keyword().isEmpty()) result.add(cb.or(contains(cb, user, "realName", filter.keyword()),
                    contains(cb, user, "username", filter.keyword()), contains(cb, user, "phone", filter.keyword())));
            if (!filter.realName().isEmpty()) result.add(contains(cb, user, "realName", filter.realName()));
            if (!filter.username().isEmpty()) result.add(contains(cb, user, "username", filter.username()));
            if (!filter.phone().isEmpty()) result.add(contains(cb, user, "phone", filter.phone()));
            if (organizationMembers || filter.departmentId() != null || filter.teamId() != null || filter.pool()) {
                // Organization members and pool candidates are current, enabled facts.
                // ALL applies to the personnel table, never to historical membership.
                result.add(cb.equal(user.get("status"), AccountStatus.ENABLED));
                Subquery<Integer> department = query.subquery(Integer.class);
                Root<Department> d = department.from(Department.class);
                department.select(d.get("deptId")).where(cb.equal(d.get("deptId"), user.get("departmentId")),
                        cb.equal(d.get("status"), RecordStatus.ENABLED));
                result.add(cb.not(user.get("position").in(Position.ADMIN, Position.FOUNDER)));
                if (filter.pool()) result.add(cb.not(cb.exists(department)));
                if (filter.departmentId() != null) {
                    result.add(cb.equal(user.get("departmentId"), filter.departmentId()));
                    result.add(cb.exists(department));
                }
                if (filter.teamId() != null) {
                    Subquery<Integer> team = query.subquery(Integer.class);
                    Root<Team> t = team.from(Team.class);
                    Root<Department> td = team.from(Department.class);
                    team.select(t.get("teamId")).where(cb.equal(t.get("teamId"), user.get("teamId")),
                            cb.equal(t.get("deptId"), user.get("departmentId")),
                            cb.equal(td.get("deptId"), t.get("deptId")),
                            cb.equal(t.get("status"), RecordStatus.ENABLED),
                            cb.equal(td.get("status"), RecordStatus.ENABLED));
                    result.add(cb.equal(user.get("teamId"), filter.teamId()));
                    result.add(cb.exists(team));
                }
            }
            return result.toArray(Predicate[]::new);
        }

        private static Predicate contains(CriteriaBuilder cb, Root<User> user, String field, String text) {
            String escaped = text.toLowerCase(Locale.ROOT).replace("!", "!!").replace("%", "!%").replace("_", "!_");
            return cb.like(cb.lower(cb.coalesce(user.<String>get(field), "")), "%" + escaped + "%", '!');
        }

        private static Expression<?> orderExpression(CriteriaBuilder cb, Root<User> user, String field) {
            if ("position".equals(field)) {
                CriteriaBuilder.Case<String> position = cb.selectCase();
                for (Position value : Position.values()) position.when(cb.equal(user.get("position"), value), value.name());
                return position.otherwise("");
            }
            if ("status".equals(field)) {
                return cb.<String>selectCase().when(cb.equal(user.get("status"), AccountStatus.DISABLED), "DISABLED")
                        .otherwise("ENABLED");
            }
            if ("realName".equals(field) || "username".equals(field) || "phone".equals(field)) {
                return cb.lower(cb.coalesce(user.<String>get(field), ""));
            }
            return user.get("id");
        }
    }

    /** 延迟初始化的哑散列值：只在第一次需要时算，不拖慢启动。 */
    final class DummyHash {

        private static final String HASH =
                PASSWORD_ENCODER.encode(java.util.UUID.randomUUID().toString());

        private DummyHash() {
        }
    }
}
