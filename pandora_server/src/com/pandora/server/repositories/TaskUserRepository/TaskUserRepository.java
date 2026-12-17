package com.pandora.server.repositories.TaskUserRepository;

import com.pandora.server.repositories.TaskRepository.TaskRepository;

import com.pandora.server.schema.TaskUser;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import com.pandora.server.schema.Task;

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

    @Query("SELECT tu FROM TaskUser tu WHERE tu.taskId IN :taskIds AND tu.disabled = false ORDER BY tu.id ASC")
    List<TaskUser> findActiveByTaskIdInChunk(@Param("taskIds") Collection<Long> taskIds);

    /** 按任务标识集合批量读取有效关联人；每 500 个标识一条集合查询。 */
    default List<TaskUser> findActiveByTaskIdIn(Collection<Long> taskIds) {
        if (taskIds == null || taskIds.isEmpty()) {
            return List.of();
        }
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(taskIds));
        List<TaskUser> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findActiveByTaskIdInChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size()))));
        }
        return result;
    }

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
            + "WHERE tu.userId = :userId AND tu.displayOrder IS NOT NULL "
            + "AND tu.taskId IN :taskIds")
    int clearDisplayOrdersForTasks(@Param("userId") Long userId,
                                   @Param("taskIds") Collection<Long> taskIds);

    /**
     * 部门归档在同一事务内清空该部门全部任务的个人顺序。
     *
     * <p>跨 user（含 disabled 行）清空所有非空值；不删除/失效关系，不写任务。
     * 不使用 clearAutomatically，保留调用方事务中已加载的部门/团队状态。
     */
    @Modifying(flushAutomatically = true)
    @Query("UPDATE TaskUser tu SET tu.displayOrder = null "
            + "WHERE tu.displayOrder IS NOT NULL "
            + "AND tu.taskId IN (SELECT t.id FROM Task t WHERE t.departmentId = :departmentId)")
    int clearDisplayOrdersForDepartment(@Param("departmentId") int departmentId);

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

}
