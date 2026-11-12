package com.pandora.server.repositories;

import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.Optional;

/**
 * 任务表的数据访问。
 *
 * <p><b>刻意不继承 {@code JpaRepository}</b>：它自带 {@code delete} / {@code deleteById} /
 * {@code deleteAll}，而 {@code standard--backend-data-model-common} 要求
 * 「数据访问层不提供针对实体表的物理删除能力」。把删除能力从这一层拿掉，
 * 误用就无从发生 —— 这比在注释里写「不要调用删除」可靠。
 *
 * <h2>为什么可见范围要落到 SQL 而不是取回后再筛</h2>
 *
 * <p>「自己或下级」的可见范围若在内存里过滤，分页就是错的：被筛掉的条目会占掉
 * 一页里的名额，客户端拿到偏短的页、{@code total} 偏大，翻页时还会漏项。
 * 故本层按创建者与有效关联人两侧过滤，排序与分页都在过滤后的集合上进行；
 * 两侧的并集写在一条 JPQL 里，{@code countQuery} 使用同一条件。
 *
 * <p>见 openspec/specs/backend--task/spec.md、
 * openspec/specs/standard--api-read-pattern/spec.md 与
 * openspec/specs/standard--backend-data-access/spec.md。
 */
public interface TaskRepository extends Repository<Task, Long> {

    /**
     * 任务查询的排序口径，两处集合查询共用同一份。
     *
     * <p>写成常量而不是各抄一遍：排序是<b>一条</b>要求（依次比较四项），
     * 抄成两份后必然各自漂移，而漂移只会在两处结果不一致时才被发现。
     *
     * <p>四项键：① 进行中先于已完成；② 对外截止时刻近者先（全天任务取结束业务日
     * 末尾，见 V36 的 {@code effective_end_time}）；③ 创建时间新者先；
     * ④ 任务 id 兜底。第 ④ 项只用于让同一输入两次查询得到同一顺序，
     * <b>不是新的业务优先级</b>；排序不含优先级概念（该概念与字段已废除）。
     */
    String ORDER_BY = "ORDER BY CASE WHEN t.status = :firstStatus THEN 0 ELSE 1 END ASC, "
            + "t.effectiveEndTime ASC, "
            + "t.createdTime DESC, "
            + "t.id ASC";

    String FILTER = "FROM Task t WHERE t.disabled = false AND t.status IN :statuses";

    /**
     * 关键词匹配名称、详情或有效关联人的姓名/账号，按字面子串处理。
     *
     * <p>用 {@code LOCATE(LOWER(...))} 而不是 LIKE：用户输入的 {@code %}/{@code _}
     * 不应变成通配符，也不需要额外拼接转义串。该条件与权限/状态/日期条件在同一条
     * JPQL 中，countQuery 复用同一段。
     */
    String KEYWORD_FILTER = " AND (:keyword IS NULL"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.name)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.detail)) > 0"
            + " OR EXISTS (SELECT tu.id FROM TaskUser tu, User u"
            + " WHERE tu.taskId = t.id AND tu.disabled = false AND u.id = tu.userId"
            + " AND u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND (LOCATE(LOWER(:keyword), LOWER(u.realName)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(u.username)) > 0)))";

    /** 闭区间交集：任务区间与请求区间有重叠，边界相等算相交。 */
    String RANGE_FILTER = " AND (:rangeStart IS NULL"
            + " OR (t.startTime <= :rangeEnd AND t.endTime >= :rangeStart))";

    String KEYWORD_RANGE_FILTER = KEYWORD_FILTER + RANGE_FILTER;

    /**
     * 日期相交判据（含全天任务）。
     *
     * <p>非全天任务按绝对时刻闭区间相交。全天任务库里存的是原始时刻，对外呈现却按业务日
     * 覆盖整天：若仍比较原始时刻，原始 {@code 18:00–09:00} 的全天任务查「当天 12:00」会漏掉。
     * 因此把请求区间外扩成两个业务日边界参数 —— {@code rangeDayStart} 为 rangeStart 当日
     * {@code 00:00}，{@code rangeDayEndExclusive} 为 rangeEnd 次日 {@code 00:00} ——
     * 全天任务只要原始起止落在其中，就与归整后的整日区间相交。
     *
     * <p>数据页与 {@code countQuery} 复用同一段判据，分页与 {@code total} 不会错位。
     */
    String ALL_DAY_RANGE_FILTER = " AND (:rangeStart IS NULL"
            + " OR (t.allDay = false AND t.startTime <= :rangeEnd AND t.endTime >= :rangeStart)"
            + " OR (t.allDay = true AND t.startTime < :rangeDayEndExclusive"
            + " AND t.endTime >= :rangeDayStart))";

    String KEYWORD_ALL_DAY_RANGE_FILTER = KEYWORD_FILTER + ALL_DAY_RANGE_FILTER;

    /**
     * `associatedOnly` 为 true 时只保留「我是有效关联人」的任务。
     *
     * <p>在既有可见范围之上再收窄，因此不会扩大任何人能看到的集合；子查询按
     * 当前操作者单独取关联，不复用可见范围的「自己或下级」集合，否则会把下属
     * 参与的任务也算成「我参与」。
     */
    String ASSOCIATED_ONLY_FILTER = " AND (:associatedOnly = false"
            + " OR (t.id IN "
            + "(SELECT tu2.taskId FROM TaskUser tu2 WHERE tu2.userId = :actorId"
            + " AND tu2.disabled = false)))";

    /**
     * `mineOnly` 为 true 时只保留「我创建」或「我有效关联」的任务。
     *
     * <p>它是任务列表默认口径：本人创建但未关联本人、以及他人创建但有效关联本人的
     * 任务都在集合内；下级创建且我既未创建也未关联的任务不进入集合。与
     * {@link #ASSOCIATED_ONLY_FILTER} 的差别正是前者还包含「我创建但未关联我」。
     * 该条件在既有可见范围之上再收窄，不扩大任何人能看到的集合。子查询按当前
     * 操作者单独取关联，不复用可见范围的「自己或下级」集合。
     */
    String MINE_ONLY_FILTER = " AND (:mineOnly = false"
            + " OR t.creatorId = :actorId"
            + " OR t.id IN "
            + "(SELECT tu3.taskId FROM TaskUser tu3 WHERE tu3.userId = :actorId"
            + " AND tu3.disabled = false))";

    /**
     * 事件类型（{@code PERSONAL} / {@code COMPANY}）按<b>查看者</b>派生收窄。
     *
     * <p>来源不是存储列，因此条件只能是「创建者是不是我」：
     * {@code PERSONAL} 只看我创建的任务，{@code COMPANY} 只看他人创建给我的任务。
     * 取值与 {@code TaskSummaryResponse.source} 同一判定，避免列表筛选与展示不一致。
     * 传空表示不限事件类型；未知取值由控制器绑定失败返回校验错误，不进入 SQL。
     */
    String EVENT_TYPE_FILTER = " AND (:eventType IS NULL"
            + " OR (:eventType = 'PERSONAL' AND t.creatorId = :actorId)"
            + " OR (:eventType = 'COMPANY' AND t.creatorId <> :actorId))";

    /**
     * 目标人员过滤：只保留该用户存在有效 {@code task_user} 关联的任务。
     *
     * <p>它是额外 AND 条件，必须与查看者原有范围、状态、关键词与日期一起落到同一条
     * JPQL；不能取回后再筛，否则分页与 total 会错位。
     */
    String TARGET_USER_FILTER = " AND t.id IN (SELECT tuTarget.taskId FROM TaskUser tuTarget"
            + " WHERE tuTarget.userId = :targetUserId AND tuTarget.disabled = false)";

    Task save(Task task);

    /** 按标识读取未逻辑删除的任务。已逻辑删除的记录不再可见。 */
    Optional<Task> findByIdAndDisabledFalse(Long id);

    /**
     * 无锁读取关联写入所需的最小任务事实，不把 {@link Task} 实体载入一级缓存。
     *
     * <p>关联替换在锁用户之前做权限/状态预检；若这里返回实体，等用户锁期间任务
     * 被关闭后，锁后的 {@code findByIdAndDisabledFalseForUpdate} 会复用旧实体。
     */
    @Query("SELECT new com.pandora.server.requests.TaskAccessSnapshot("
            + "t.id, t.creatorId, t.status) "
            + "FROM Task t WHERE t.id = :id AND t.disabled = false")
    Optional<TaskAccessSnapshot> findAccessSnapshotById(@Param("id") Long id);

    /**
     * 对任务行加悲观写锁并返回同一最小快照，保证用户锁之后读到的是当前状态。
     *
     * <p>投影不产生实体缓存，因此不会把锁前的旧任务对象带进锁后的判定。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT new com.pandora.server.requests.TaskAccessSnapshot("
            + "t.id, t.creatorId, t.status) "
            + "FROM Task t WHERE t.id = :id AND t.disabled = false")
    Optional<TaskAccessSnapshot> findAccessSnapshotByIdForUpdate(@Param("id") Long id);

    /**
     * 以行锁读取任务：内容编辑在同一事务内「读取 → 校验 → 修改 → 提交」。
     *
     * <p><b>为什么必须加锁</b>：Hibernate 默认的实体 UPDATE 会带上 status 与
     * completedTime 列。若编辑只做普通读取，另一事务的审核／终止可能在读取与 flush
     * 之间提交，编辑随后用旧值把已提交的状态覆盖回去（已完成任务被重新打开、
     * 已审核决定被旧的待审核覆盖）。加行锁后，状态写入只能排在编辑提交之后，
     * 条件更新会基于新状态重新判定。
     *
     * <p>它与 {@link #updateStatusIfCurrent} 的关系：所有状态写入都走带状态谓词的
     * UPDATE，该 UPDATE 本身会锁行；编辑用 {@code SELECT ... FOR UPDATE} 读取，
     * 两侧互斥，因此不存在「只在最后一次状态 UPDATE 上加 CAS」的窗口。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM Task t WHERE t.id = :id AND t.disabled = false")
    Optional<Task> findByIdAndDisabledFalseForUpdate(@Param("id") Long id);

    /**
     * 集合读取：不按创建者收窄，供完全放行的查看准则使用。
     *
     * @param statuses 该场景已确认的状态边界；待审核与已驳回不因排序需要被纳入
     */
    default Page<Task> findSummaries(Collection<TaskStatus> statuses, Pageable pageable) {
        return findSummariesOrderedBy(statuses, TaskStatus.IN_PROGRESS, pageable);
    }

    @Query(value = "SELECT t " + FILTER + " " + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER)
    Page<Task> findSummariesOrderedBy(@Param("statuses") Collection<TaskStatus> statuses,
                                      @Param("firstStatus") TaskStatus firstStatus,
                                      Pageable pageable);

    /**
     * 集合读取：只按创建者集合收窄，供 {@code crt} 这类不读取关联事实的查看准则使用。
     *
     * <p>{@code creatorIds} 为空时调用方应直接返回空页而不查询 —— 空集合的 {@code IN}
     * 在 SQL 里是无意义的比较，不该靠它的副作用表达「什么都看不到」。
     */
    default Page<Task> findSummariesForCreators(Collection<TaskStatus> statuses,
                                                Collection<Long> creatorIds,
                                                Pageable pageable) {
        return findSummariesForCreatorsOrderedBy(statuses, TaskStatus.IN_PROGRESS, creatorIds, pageable);
    }

    @Query(value = "SELECT t " + FILTER + " AND t.creatorId IN :creatorIds " + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + " AND t.creatorId IN :creatorIds")
    Page<Task> findSummariesForCreatorsOrderedBy(@Param("statuses") Collection<TaskStatus> statuses,
                                                 @Param("firstStatus") TaskStatus firstStatus,
                                                 @Param("creatorIds") Collection<Long> creatorIds,
                                                 Pageable pageable);

    /**
     * 集合读取：创建者属于给定集合，<b>或</b>任务经有效关系关联给给定用户。
     *
     * <p>这是 `hie`/`slf` 的集合口径：两项条件在<b>同一条 SQL</b> 里合并，过滤先于
     * 排序与分页。若改成取回后再按关联裁剪，被裁掉的条目会占掉一页的名额，
     * {@code total} 也会偏大 —— 那正是本条要求把可见范围落到仓储的原因。
     *
     * <p>{@code associatedUserIds} 为空时调用方应走
     * {@link #findSummariesForCreatorsOrderedBy}，不要构造空集合的 {@code IN}；
     * {@code creatorIds} 与 {@code associatedUserIds} 同时为空则完全看不到任务，
     * 应由调用方直接返回空页。
     */
    default Page<Task> findSummariesForVisibility(Collection<TaskStatus> statuses,
                                                  Collection<Long> creatorIds,
                                                  Collection<Long> associatedUserIds,
                                                  Pageable pageable) {
        return findSummariesForVisibilityOrderedBy(
                statuses, TaskStatus.IN_PROGRESS, creatorIds, associatedUserIds, pageable);
    }

    @Query(value = "SELECT t " + FILTER
            + " AND (t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId IN :associatedUserIds AND tu.disabled = false)) "
            + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER
                    + " AND (t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu "
                    + "WHERE tu.userId IN :associatedUserIds AND tu.disabled = false))")
    Page<Task> findSummariesForVisibilityOrderedBy(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            Pageable pageable);

    /** 带关键词/日期过滤的完全放行查询；关键词或日期为空时由同一 JPQL 跳过。 */
    default Page<Task> findSummariesFiltered(Collection<TaskStatus> statuses,
                                             String keyword,
                                             Instant rangeStart,
                                             Instant rangeEnd,
                                             Pageable pageable) {
        return findSummariesFilteredOrderedBy(
                statuses, TaskStatus.IN_PROGRESS, keyword, rangeStart, rangeEnd, pageable);
    }

    @Query(value = "SELECT t " + FILTER + KEYWORD_RANGE_FILTER + " " + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_RANGE_FILTER)
    Page<Task> findSummariesFilteredOrderedBy(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            Pageable pageable);

    /** 带关键词/日期过滤、只按创建者收窄的查询。 */
    default Page<Task> findSummariesForCreatorsFiltered(Collection<TaskStatus> statuses,
                                                        Collection<Long> creatorIds,
                                                        String keyword,
                                                        Instant rangeStart,
                                                        Instant rangeEnd,
                                                        Pageable pageable) {
        return findSummariesForCreatorsFilteredOrderedBy(
                statuses, TaskStatus.IN_PROGRESS, creatorIds, keyword, rangeStart, rangeEnd, pageable);
    }

    @Query(value = "SELECT t " + FILTER + KEYWORD_RANGE_FILTER
            + " AND t.creatorId IN :creatorIds " + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_RANGE_FILTER
                    + " AND t.creatorId IN :creatorIds")
    Page<Task> findSummariesForCreatorsFilteredOrderedBy(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            Pageable pageable);

    /** 带关键词/日期过滤、创建者与有效关联人取并集的查询。 */
    default Page<Task> findSummariesForVisibilityFiltered(Collection<TaskStatus> statuses,
                                                          Collection<Long> creatorIds,
                                                          Collection<Long> associatedUserIds,
                                                          String keyword,
                                                          Instant rangeStart,
                                                          Instant rangeEnd,
                                                          Pageable pageable) {
        return findSummariesForVisibilityFilteredOrderedBy(
                statuses, TaskStatus.IN_PROGRESS, creatorIds, associatedUserIds,
                keyword, rangeStart, rangeEnd, pageable);
    }

    @Query(value = "SELECT t " + FILTER + KEYWORD_RANGE_FILTER
            + " AND (t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId IN :associatedUserIds AND tu.disabled = false)) "
            + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_RANGE_FILTER
                    + " AND (t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu "
                    + "WHERE tu.userId IN :associatedUserIds AND tu.disabled = false))")
    Page<Task> findSummariesForVisibilityFilteredOrderedBy(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            Pageable pageable);

    /**
     * 任务管理搜索与日历范围读取：摘要投影 + 状态/关键词/日期/可见范围同一条查询。
     *
     * <p>日期采用闭区间相交判据：{@code task.startTime <= rangeEnd && task.endTime >= rangeStart}。
     * 关键词与日期条件复用 {@link #KEYWORD_RANGE_FILTER}，与按实体取数的查询保持同一份 SQL 判据。
     *
     * <p>方法名与按实体取数的 {@code findSummaries*} 区分：同名重载会让人以为两者只是返回类型
     * 不同，而这里真正变化的是投影与「不加载详情」的取数方式。
     *
     * <p>{@code unrestricted} 为 true 时不按调用者收窄；受限分支的 {@code creatorIds} /
     * {@code associatedUserIds} 由调用方补上不存在的标识，避免发出空集合的 {@code IN}。
     */
    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + KEYWORD_ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER)
    Page<TaskListRow> findSummaryRowsFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("associatedOnly") boolean associatedOnly,
            @Param("mineOnly") boolean mineOnly,
            @Param("eventType") String eventType,
            @Param("actorId") Long actorId,
            Pageable pageable);

    /**
     * 目标人员视图：查看者范围 AND 目标用户的有效关联，再 AND 关键词/日期。
     *
     * <p>与 {@link #findSummaryRowsFiltered} 共用同一批过滤片段（含全天任务的日期判据）
     * 与排序；目标用户条件只收窄集合，不扩大查看者范围。{@code countQuery} 使用同一谓词。
     */
    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + KEYWORD_ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + TARGET_USER_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + TARGET_USER_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER)
    Page<TaskListRow> findSummaryRowsForTargetFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("targetUserId") Long targetUserId,
            @Param("mineOnly") boolean mineOnly,
            @Param("eventType") String eventType,
            @Param("actorId") Long actorId,
            Pageable pageable);

    String EXPANDED_KEYWORD_FILTER = " AND (:keyword IS NULL"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.name)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.detail)) > 0"
            + " OR EXISTS (SELECT tu.id FROM TaskUser tu, User u"
            + " WHERE tu.taskId = t.id AND tu.disabled = false AND u.id = tu.userId"
            + " AND u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND (LOCATE(LOWER(:keyword), LOWER(u.realName)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(u.username)) > 0"
            + " OR u.id IN :searchUserIds)))";

    /** 仅取启用且仍有有效任务关联的人员最小投影，禁止作为 API 响应。 */
    @Query("SELECT DISTINCT new com.pandora.server.requests.TaskSearchPerson("
            + "u.id, u.realName, u.username, u.phone) FROM User u"
            + " WHERE u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND EXISTS (SELECT tu.id FROM TaskUser tu, Task t"
            + " WHERE tu.userId = u.id AND tu.disabled = false AND tu.taskId = t.id AND t.disabled = false)")
    java.util.List<com.pandora.server.requests.TaskSearchPerson> findSearchPeople();

    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER)
    Page<TaskListRow> findSummaryRowsWithPeopleFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("searchUserIds") Collection<Long> searchUserIds,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("associatedOnly") boolean associatedOnly,
            @Param("mineOnly") boolean mineOnly,
            @Param("eventType") String eventType,
            @Param("actorId") Long actorId,
            Pageable pageable);

    /** 目标人员视图 + 人员关键词过滤；可见范围与目标关联仍在同一条 JPQL 内 AND。 */
    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + TARGET_USER_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER + ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + TARGET_USER_FILTER + MINE_ONLY_FILTER + EVENT_TYPE_FILTER)
    Page<TaskListRow> findSummaryRowsWithPeopleForTargetFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("searchUserIds") Collection<Long> searchUserIds,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("targetUserId") Long targetUserId,
            @Param("mineOnly") boolean mineOnly,
            @Param("eventType") String eventType,
            @Param("actorId") Long actorId,
            Pageable pageable);

    /**
     * 完成率的分子：结束时间落在 {@code [from, to)} 内、且状态为给定值的任务数。
     *
     * <p>用半开区间的两个比较而不是 {@code BETWEEN}：{@code BETWEEN} 的右端是含的，
     * 要表达「到月末为止」就得构造一个「当月最后一刻」，而那一刻的精度取决于列类型 ——
     * 半开区间没有这个问题，月末边界也不会漏掉当天最后一毫秒的记录。
     */
    @Query("SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.status = :status "
            + "AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusInWindow(@Param("status") TaskStatus status,
                               @Param("from") Instant from,
                               @Param("to") Instant to);

    /** 完成率的分母：结束时间落在 {@code [from, to)} 内、状态属于给定集合的任务数。 */
    @Query("SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.status IN :statuses "
            + "AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusesInWindow(@Param("statuses") Collection<TaskStatus> statuses,
                                 @Param("from") Instant from,
                                 @Param("to") Instant to);

    /**
     * 目标员工在指定月份内的任务计数。
     *
     * <p>集合必须同时满足三件事：目标人员存在有效 {@code task_user} 关联；查看者
     * 原有任务可见范围；截止时间落在业务月半开区间内。计数与列表查询使用同一组
     * 关联/可见范围谓词，不按创建人推断关联，也不使用公司全局完成率。
     */
    @Query("SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.status IN :statuses "
            + "AND t.endTime >= :from AND t.endTime < :to "
            + "AND EXISTS (SELECT tu.id FROM TaskUser tu WHERE tu.taskId = t.id "
            + "AND tu.userId = :targetUserId AND tu.disabled = false) "
            + "AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu2.taskId FROM TaskUser tu2 WHERE tu2.userId IN :associatedUserIds "
            + "AND tu2.disabled = false))")
    long countTargetTasksInWindow(@Param("statuses") Collection<TaskStatus> statuses,
                                  @Param("targetUserId") Long targetUserId,
                                  @Param("from") Instant from,
                                  @Param("to") Instant to,
                                  @Param("unrestricted") boolean unrestricted,
                                  @Param("creatorIds") Collection<Long> creatorIds,
                                  @Param("associatedUserIds") Collection<Long> associatedUserIds);

    /**
     * 条件状态转换：<b>仅当任务仍处于 {@code expected} 时才改为 {@code target}</b>，
     * 返回受影响行数。
     *
     * <p>这是审核、驳回重提与终止的唯一状态写入口。审核是一次有状态约束的独立动作：
     * 两名上级同时审核同一待审核任务时，数据库只会让其中一个的条件成立，
     * 另一个得到 0 行 —— 业务层据此返回状态冲突，而不是先读后写地互相覆盖。
     *
     * <p>{@code completedTime} 由调用方给出：终止时写入时刻，审核与重提一律传
     * {@code null}（驳回不填写表示实际完成的完成时间）。
     *
     * <p>清空持久化上下文，使同一事务内随后读取到的是转换后的真实状态。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE Task t SET t.status = :target, t.completedTime = :completedTime "
            + "WHERE t.id = :id AND t.status = :expected AND t.disabled = false")
    int updateStatusIfCurrent(@Param("id") Long id,
                              @Param("expected") TaskStatus expected,
                              @Param("target") TaskStatus target,
                              @Param("completedTime") Instant completedTime);
}
