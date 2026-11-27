package com.pandora.server.repositories.DepartmentRepository;

import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import com.pandora.server.schema.Team;

/**
 * 部门表的数据访问。
 *
 * <p>刻意继承 {@link Repository} 而不是 {@code JpaRepository}：后者的
 * {@code delete*} 一族会把物理删除能力暴露出来，而全系统只允许逻辑删除
 * （{@code standard--backend-data-model-common} 的「数据访问层无物理删除」）。
 * 一句话删掉一个继承，比在评审里逐次核对「没有人调用 delete」可靠。
 */
public interface DepartmentRepository extends Repository<Department, Integer> {

    /** 写入或更新一条部门记录。 */
    Department save(Department department);

    Optional<Department> findByDeptId(Integer deptId);

    /** 按标识读取仍有效的部门。 */
    Optional<Department> findByDeptIdAndStatus(Integer deptId, RecordStatus status);

    /**
     * 任务写事务的部门共享读锁。锁语句自身以 ENABLED 为条件做当前锁定读，
     * 不依赖一级缓存中的旧部门状态；共享锁允许同部门多个任务写并发。
     */
    @Lock(LockModeType.PESSIMISTIC_READ)
    @Query("select d from Department d where d.deptId = :deptId and d.status = :status")
    Optional<Department> lockByDeptIdAndStatusForShare(@Param("deptId") Integer deptId,
                                                       @Param("status") RecordStatus status);

    /**
     * 对仍有效的部门行取得数据库写锁。
     *
     * <p>用一条无实际字段变化的 UPDATE 取得行锁：MySQL/InnoDB 锁住目标行，SQLite
     * 取得数据库写锁。锁由调用方事务持有，直到提交或回滚。团队创建/负责人变更、
     * 用户—部门关系新增/移除、团队成员新增都以这一行为串行化点，避免应用内锁在
     * 多实例部署时失效。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Department d set d.deptName = d.deptName "
            + "where d.deptId = :deptId and d.status = :status")
    int lockByDeptIdAndStatus(@Param("deptId") Integer deptId,
                              @Param("status") RecordStatus status);

    /**
     * 按团队标识锁定其所属部门行，不先加载 Team 实体。
     *
     * <p>锁语句本身通过子查询取得当前部门并加写锁，避免先普通读取导致 SQLite
     * 读事务升级写锁失败，也避免把 Team 实体提前放进一级缓存。影响行数为 0
     * 表示团队或部门当前不可用。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Department d set d.deptName = d.deptName "
            + "where d.status = :deptStatus and d.deptId = "
            + "(select t.deptId from Team t where t.teamId = :teamId and t.status = :teamStatus)")
    int lockByTeamId(@Param("teamId") Integer teamId,
                     @Param("teamStatus") RecordStatus teamStatus,
                     @Param("deptStatus") RecordStatus deptStatus);

    /**
     * 集合读取：直接按页取回摘要字段，并把稳定排序的键交给数据库。
     *
     * <p>返回的是 {@link DepartmentSummary} 而不是 {@link Department}：投影在查询里完成，
     * 不把 {@code status}、{@code created_at}、{@code updated_at} 取回来再丢掉
     * （{@code standard--backend-data-access} 的「读取按场景选择字段并分页」）。
     * 排序键 {@code deptName}、{@code deptId} 都在摘要里，跨页时不重不漏。
     */
    @Query(value = """
            select new com.pandora.server.requests.DepartmentSummary(d.deptId, d.deptName, d.leaderId)
            from Department d
            where d.status = :status and d.deptName like concat('%', :name, '%')
            order by d.deptName asc, d.deptId asc
            """,
            countQuery = """
            select count(d)
            from Department d
            where d.status = :status and d.deptName like concat('%', :name, '%')
            """)
    Page<DepartmentSummary> findSummaries(@Param("status") RecordStatus status,
                                          @Param("name") String name,
                                          Pageable pageable);

    /** 部门数：只计未逻辑删除的记录。 */
    long countByStatus(RecordStatus status);

    /**
     * 按标识批量读取仍有效的部门。
     *
     * <p>供用户详情把多条成员关系一次映射为部门摘要，避免逐条查询；调用方只在
     * 已确认关系有效后使用，本方法不改变关系状态。
     */
    List<Department> findByDeptIdInAndStatus(Collection<Integer> deptIds, RecordStatus status);

    /**
     * 按负责人读取仍有效的部门。
     *
     * <p>供职位变更前的组织上限判定使用：负责人关系与部门成员关系是两类事实，
     * 不能从用户—部门关系反推。
     */
    List<Department> findByLeaderIdAndStatus(Long leaderId, RecordStatus status);

    /**
     * 该用户负责的全部部门标识，不论部门是否已停用，按标识升序。
     *
     * <p>离职清理要清空所有指向该用户的负责人引用，包括已停用部门上的遗留值；
     * 排序结果直接作为锁顺序输入。
     */
    @Query("select d.deptId from Department d where d.leaderId = :leaderId order by d.deptId asc")
    List<Integer> findDeptIdsByLeaderId(@Param("leaderId") Long leaderId);

    /** 某部门的负责人标识（可能为空）；供修正编排收集受影响用户。 */
    @Query("select d.leaderId from Department d where d.deptId = :deptId and d.leaderId is not null")
    Optional<Long> findLeaderIdByDeptId(@Param("deptId") Integer deptId);

    /**
     * 按标识对任意状态的部门行取数据库写锁，不改变字段值。
     *
     * <p>离职级联在用户锁之后按部门标识升序调用，避免与组织写路径形成
     * 「先部门再用户」的反向锁序。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Department d set d.deptName = d.deptName where d.deptId = :deptId")
    int lockByDeptId(@Param("deptId") Integer deptId);

    /**
     * 清空所有指向该用户的部门负责人引用，返回影响行数。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Department d set d.leaderId = null where d.leaderId = :leaderId")
    int clearLeaderByLeaderId(@Param("leaderId") Long leaderId);
}
