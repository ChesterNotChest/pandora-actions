package com.pandora.server.repositories;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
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
import java.util.List;
import java.util.Optional;

/**
 * 任务—用户关系表的数据访问。
 *
 * <p><b>刻意不继承 {@code JpaRepository}</b>：它自带物理删除能力，而
 * {@code standard--backend-data-model-common} 要求数据访问层不提供针对实体表的物理删除。
 * 本表的关系「移除」是置 {@code disabled}，不是删除行。
 *
 * <h2>为什么本人关联任务的查询写在本仓储</h2>
 *
 * <p>「本人关联任务」的集合由关系表与任务表共同决定：关系表给出关联事实，任务表给出
 * 排序与可见范围。查询放在关系这一侧，是为了让过滤（本人有效关联）与排序在<b>一条
 * SQL</b> 内完成 —— 分页与去重才有意义。排序串直接引用
 * {@link TaskRepository#ORDER_BY}，不复制第二份四键排序：抄成两份后必然各自漂移。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md、
 * openspec/specs/standard--api-read-pattern/spec.md 与
 * openspec/specs/standard--backend-data-access/spec.md。
 */
public interface TaskUserRepository extends Repository<TaskUser, Long> {

    TaskUser save(TaskUser relation);

    /** 全量读取，仅供内部授权事实变化后的重算使用。 */
    List<TaskUser> findAll();

    /**
     * 按任务读取全部关系行，<b>包含已失效的</b>。
     *
     * <p>整组替换关联人时用得到：同一对标识只有一行，重新关联要复活它，
     * 而不是插一条新行。
     */
    List<TaskUser> findByTaskIdOrderByIdAsc(Long taskId);

    /**
     * 仅取本任务涉及的关联用户标识，供加锁前构造用户锁集合；投影不加载实体，
     * 避免锁后按旧持久化上下文判断“替换前”的集合。
     */
    @Query("SELECT tu.userId FROM TaskUser tu WHERE tu.taskId = :taskId")
    List<Long> findUserIdsByTaskId(@Param("taskId") Long taskId);

    /**
     * 按任务读取全部关系行并加写锁，供整组替换在任务行锁内比较「替换前 = 替换后」。
     *
     * <p>比较必须与写入使用同一份锁内快照：先读后锁会把等待期间其它事务已提交的
     * 关联变化当成没发生，重审判定因此漏判；加锁读取同时保证 REPEATABLE READ 下
     * 读到最新已提交行，而不是事务起始快照。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT tu FROM TaskUser tu WHERE tu.taskId = :taskId ORDER BY tu.id ASC")
    List<TaskUser> findByTaskIdOrderByIdAscForUpdate(@Param("taskId") Long taskId);

    /** 按任务读取有效关联人，稳定按行标识排序。 */
    List<TaskUser> findByTaskIdAndDisabledFalseOrderByIdAsc(Long taskId);

    /**
     * 按用户读取全部有效关系，稳定按行标识排序。
     *
     * <p>这是「按任一端查询得到该端的完整关系集合」的用户端：包含未入选个人名单
     * （{@code displayOrder} 为空）的关系，供调用模块引用。任务端的对应查询是
     * {@link #findByTaskIdAndDisabledFalseOrderByIdAsc(Long)}。
     */
    List<TaskUser> findByUserIdAndDisabledFalseOrderByIdAsc(Long userId);

    /** 同一对标识的任意一行（含已失效）。逻辑唯一键保证至多一行。 */
    Optional<TaskUser> findByTaskIdAndUserId(Long taskId, Long userId);

    /** 本人已入选个人名单的关系行，按展示顺序升序。 */
    List<TaskUser> findByUserIdAndDisplayOrderIsNotNullAndDisabledFalseOrderByDisplayOrderAsc(Long userId);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE TaskUser tu SET tu.displayOrder = null "
            + "WHERE tu.userId = :userId AND tu.displayOrder IS NOT NULL")
    int clearDisplayOrders(@Param("userId") Long userId);

    /**
     * 任务生命周期终止时联动失效该任务的全部有效关系，并清空展示顺序。
     *
     * <p>删除任务不是“只让读取看不到”：关系行必须同事务停用，否则个人十大名单
     * 会继续保留不可见条目的顺序槽。只更新有效行，历史失效行不重写。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE TaskUser tu SET tu.disabled = true, tu.displayOrder = null "
            + "WHERE tu.taskId = :taskId AND tu.disabled = false")
    int disableActiveByTaskId(@Param("taskId") Long taskId);

    /**
     * 用户失去有效身份时联动失效其全部有效任务关系，并清空展示顺序。
     *
     * <p>与离职清理共用；只处理有效行，重复调用幂等。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE TaskUser tu SET tu.disabled = true, tu.displayOrder = null "
            + "WHERE tu.userId = :userId AND tu.disabled = false")
    int disableActiveByUserId(@Param("userId") Long userId);

    /**
     * 写入一条关系的展示顺序，返回受影响行数。
     *
     * <p>只有「有效关联」才能入选：条件里带 {@code tu.disabled = false}。
     * 0 行表示关系在读取与写入之间已失效（并发），由服务层映射为状态冲突。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE TaskUser tu SET tu.displayOrder = :displayOrder "
            + "WHERE tu.taskId = :taskId AND tu.userId = :userId AND tu.disabled = false")
    int setDisplayOrder(@Param("taskId") Long taskId,
                        @Param("userId") Long userId,
                        @Param("displayOrder") int displayOrder);

    /**
     * 本人关联任务：关系有效、任务未逻辑删除。
     *
     * <p>{@code firstStatus} 只供排序串使用，不参与集合的确定 —— 过滤先于排序。
     */
    default Page<Task> findAssignedTasks(Long userId, Pageable pageable) {
        return findAssignedTasksOrderedBy(userId, TaskStatus.IN_PROGRESS, pageable);
    }

    @Query(value = "SELECT t FROM Task t WHERE t.disabled = false AND t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId = :userId AND tu.disabled = false) "
            + TaskRepository.ORDER_BY,
            countQuery = "SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu "
                    + "WHERE tu.userId = :userId AND tu.disabled = false)")
    Page<Task> findAssignedTasksOrderedBy(@Param("userId") Long userId,
                                          @Param("firstStatus") TaskStatus firstStatus,
                                          Pageable pageable);

    /**
     * 本人关联任务，且创建者属于给定集合 —— 供 {@code crt} 这类只认创建者的查看准则使用。
     *
     * <p>`hie`/`slf` 下「本人关联」本身就成立，不再按创建者收窄；那两类准则直接使用
     * {@link #findAssignedTasks}。{@code creatorIds} 为空时调用方应直接返回空页而不查询：
     * 空集合的 {@code IN} 在 SQL 里是没有意义的比较，不该靠它的副作用表达「什么都看不到」。
     */
    default Page<Task> findAssignedTasksForCreators(Long userId,
                                                    Collection<Long> creatorIds,
                                                    Pageable pageable) {
        return findAssignedTasksForCreatorsOrderedBy(
                userId, creatorIds, TaskStatus.IN_PROGRESS, pageable);
    }

    @Query(value = "SELECT t FROM Task t WHERE t.disabled = false AND t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId = :userId AND tu.disabled = false) "
            + "AND t.creatorId IN :creatorIds "
            + TaskRepository.ORDER_BY,
            countQuery = "SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu "
                    + "WHERE tu.userId = :userId AND tu.disabled = false) "
                    + "AND t.creatorId IN :creatorIds")
    Page<Task> findAssignedTasksForCreatorsOrderedBy(@Param("userId") Long userId,
                                                     @Param("creatorIds") Collection<Long> creatorIds,
                                                     @Param("firstStatus") TaskStatus firstStatus,
                                                     Pageable pageable);

    /**
     * 首页「公司十大任务」专用读取：只取本人有效关联、未逻辑删除、进行中、
     * 截止时间不早于 {@code from} 的任务，按截止时间升序、任务标识升序排列。
     *
     * <p><b>为什么另立一条查询而不复用 {@link #findAssignedTasks}</b>：主页自动前十条
     * 仍按任务模块的四键排序（进行中先于其它状态）。这个场景要求按截止时间直接排序，
     * 两种顺序不能共用同一条 {@code ORDER BY}。若在内存里重排或先取十条再筛状态，
     * 已完成/待审核任务会挤掉本应在首页出现的进行中任务；故状态过滤、日期过滤、排序
     * 与上限必须在同一条 SQL 内完成，且过滤先于 {@code Pageable} 的 limit。
     *
     * <p>{@code Pageable} 只承载 {@code limit}，不参与过滤。调用方必须在权限范围
     * 确定之后才传入，避免「先取前十条，再剔除无权限项」导致结果不足。
     *
     * <p>JPQL 的字符串里不引用 {@link TaskRepository#ORDER_BY}：那份四键排序包含状态
     * 优先级，与本场景「只看截止时间」的口径不同；复用会悄悄改变本接口排序。
     */
    @Query("SELECT t FROM Task t WHERE t.disabled = false "
            + "AND t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS "
            + "AND t.effectiveEndTime >= :from "
            + "AND t.id IN (SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId = :userId AND tu.disabled = false) "
            + "ORDER BY t.effectiveEndTime ASC, t.id ASC")
    List<Task> findUpcomingAssignedTasksOrderedByDeadline(
            @Param("userId") Long userId,
            @Param("from") Instant from,
            Pageable pageable);

    /**
     * 与 {@link #findUpcomingAssignedTasksOrderedByDeadline} 同口径，并把创建者收窄到
     * 给定集合 —— 供 {@code crt} 这类只认创建者的查看准则使用。
     *
     * <p>关联条件仍保留：本场景只展示「与当前用户有效关联」的任务，创建者准则只用于
     * 判断其中哪些可见，不能把「本人创建但未关联本人」的任务带进来。
     */
    @Query("SELECT t FROM Task t WHERE t.disabled = false "
            + "AND t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS "
            + "AND t.effectiveEndTime >= :from "
            + "AND t.id IN (SELECT tu.taskId FROM TaskUser tu "
            + "WHERE tu.userId = :userId AND tu.disabled = false) "
            + "AND t.creatorId IN :creatorIds "
            + "ORDER BY t.effectiveEndTime ASC, t.id ASC")
    List<Task> findUpcomingAssignedTasksForCreatorsOrderedByDeadline(
            @Param("userId") Long userId,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("from") Instant from,
            Pageable pageable);
}
