package com.pandora.server.repositories;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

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

    /**
     * 按任务读取全部关系行，<b>包含已失效的</b>。
     *
     * <p>整组替换关联人时用得到：同一对标识只有一行，重新关联要复活它，
     * 而不是插一条新行。
     */
    List<TaskUser> findByTaskIdOrderByIdAsc(Long taskId);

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
}
