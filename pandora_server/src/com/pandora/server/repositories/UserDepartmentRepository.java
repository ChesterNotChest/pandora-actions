package com.pandora.server.repositories;

import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

/**
 * 用户—部门关系表的数据访问。
 *
 * <p>关联表也是表，故独立成文件。解除归属是把关系置为已停用，而不是删除记录，
 * 因此本接口同样不声明任何物理删除方法。
 */
public interface UserDepartmentRepository
        extends Repository<UserDepartment, Integer>, UserDepartmentUpsertRepository {

    /** 写入或更新一条关系。 */
    UserDepartment save(UserDepartment userDepartment);

    /**
     * 按两端标识读取关系，**不论是否已停用**。
     *
     * <p>解除归属后重新加入时复用同一条记录，避免唯一键冲突；
     * 因此这里刻意不带 status 条件。
     */
    Optional<UserDepartment> findByUserIdAndDeptId(Long userId, Integer deptId);

    /**
     * 按用户端读取仍有效的关系摘要，按部门标识排序。
     *
     * <p>部门被停用后，其下关系不再属于有效组织结构；查询直接排除停用部门，
     * 而不是先返回再由调用方逐条过滤。
     */
    @Query("""
            select new com.pandora.server.requests.UserDepartmentEntry(r.userId, r.deptId)
            from UserDepartment r
            where r.userId = :userId and r.status = :status
              and r.deptId in (select d.deptId from Department d where d.status = :status)
            order by r.deptId asc
            """)
    List<UserDepartmentEntry> findEntriesByUserId(@Param("userId") Long userId,
                                                  @Param("status") RecordStatus status);

    /** 按部门端读取仍有效的关系摘要；目标部门停用时返回空。 */
    @Query("""
            select new com.pandora.server.requests.UserDepartmentEntry(r.userId, r.deptId)
            from UserDepartment r
            where r.deptId = :deptId and r.status = :status
              and r.deptId in (
                select d.deptId from Department d
                where d.deptId = :deptId and d.status = :status)
            order by r.userId asc
            """)
    List<UserDepartmentEntry> findEntriesByDeptId(@Param("deptId") Integer deptId,
                                                  @Param("status") RecordStatus status);

    /** 某用户是否已有某部门的有效归属。 */
    boolean existsByUserIdAndDeptIdAndStatus(Long userId, Integer deptId, RecordStatus status);

    /**
     * 该用户指定状态的全部部门标识，按标识升序。
     *
     * <p>离职清理在用户锁之后先据此取得部门锁；已停用关系也仍可被再次清理，
     * 但本查询只返回给定状态的关系。
     */
    @Query("select r.deptId from UserDepartment r "
            + "where r.userId = :userId and r.status = :status order by r.deptId asc")
    List<Integer> findDeptIdsByUserIdAndStatus(@Param("userId") Long userId,
                                               @Param("status") RecordStatus status);

    /**
     * 把该用户全部有效部门关系置为停用，返回影响行数。
     *
     * <p>这是离职内部命令使用的窄批量写入：保留关系行，不新增或删除关系。
     */
    @Modifying(flushAutomatically = true)
    @Query("update UserDepartment r set r.status = :disabled "
            + "where r.userId = :userId and r.status = :enabled")
    int disableActiveByUserId(@Param("userId") Long userId,
                              @Param("enabled") RecordStatus enabled,
                              @Param("disabled") RecordStatus disabled);

    /**
     * 对有效归属行取得数据库写锁，并以影响行数回答「当前是否存在」。
     *
     * <p>无实际字段变化的 UPDATE 是当前读：即使事务先前的快照较旧，等待部门锁后
     * 也能看到已提交的插入或删除。团队创建/负责人变更与团队成员新增在锁住部门后
     * 调用本方法，避免把旧快照当成当前归属。
     */
    @Modifying(flushAutomatically = true)
    @Query("update UserDepartment r set r.status = r.status "
            + "where r.userId = :userId and r.deptId = :deptId and r.status = :status")
    int lockActiveByUserIdAndDeptId(@Param("userId") Long userId,
                                    @Param("deptId") Integer deptId,
                                    @Param("status") RecordStatus status);
}
