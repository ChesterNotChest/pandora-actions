package com.pandora.server.repositories;

import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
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
 * 故本层按创建者集合过滤，排序与分页都在过滤后的集合上进行。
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
     * <p>四项键：① 进行中先于已关闭；② 结束时间近者先；③ 创建时间新者先；
     * ④ 任务 id 兜底。第 ④ 项只用于让同一输入两次查询得到同一顺序，
     * <b>不是新的业务优先级</b>；排序不含优先级概念（该概念与字段已废除）。
     */
    String ORDER_BY = "ORDER BY CASE WHEN t.status = :firstStatus THEN 0 ELSE 1 END ASC, "
            + "t.endTime ASC, "
            + "t.createdTime DESC, "
            + "t.id ASC";

    String FILTER = "FROM Task t WHERE t.disabled = false AND t.status IN :statuses";

    Task save(Task task);

    /** 按标识读取未逻辑删除的任务。已逻辑删除的记录不再可见。 */
    Optional<Task> findByIdAndDisabledFalse(Long id);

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
     * 集合读取：按创建者集合收窄，供「自己或下级」的查看准则使用。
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
     * 完成率的分子：结束时间落在 {@code [from, to)} 内、且状态为给定值的任务数。
     *
     * <p>用半开区间的两个比较而不是 {@code BETWEEN}：{@code BETWEEN} 的右端是含的，
     * 要表达「到月末为止」就得构造一个「当月最后一刻」，而那一刻的精度取决于列类型 ——
     * 半开区间没有这个问题，月末边界也不会漏掉当天最后一毫秒的记录。
     */
    @Query("SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.status = :status "
            + "AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusInWindow(@Param("status") TaskStatus status,
                               @Param("from") LocalDateTime from,
                               @Param("to") LocalDateTime to);

    /** 完成率的分母：结束时间落在 {@code [from, to)} 内、状态属于给定集合的任务数。 */
    @Query("SELECT COUNT(t) FROM Task t WHERE t.disabled = false AND t.status IN :statuses "
            + "AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusesInWindow(@Param("statuses") Collection<TaskStatus> statuses,
                                 @Param("from") LocalDateTime from,
                                 @Param("to") LocalDateTime to);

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
                              @Param("completedTime") LocalDateTime completedTime);
}
