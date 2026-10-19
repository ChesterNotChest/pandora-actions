package com.pandora.server.repositories;

import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import jakarta.persistence.LockModeType;

import java.util.List;
import java.util.Optional;

/**
 * 用户—部门关系表的数据访问。
 *
 * <p>关联表也是表，故独立成文件。解除归属是把关系置为已停用，而不是删除记录，
 * 因此本接口同样不声明任何物理删除方法。
 */
public interface UserDepartmentRepository extends Repository<UserDepartment, Integer> {

    /** 写入或更新一条关系。 */
    UserDepartment save(UserDepartment userDepartment);

    /**
     * 按两端标识读取关系，**不论是否已停用**。
     *
     * <p>解除归属后重新加入时复用同一条记录，避免唯一键冲突；
     * 因此这里刻意不带 status 条件。
     */
    Optional<UserDepartment> findByUserIdAndDeptId(Long userId, Integer deptId);

    /** 并发安全地新增或复活关系；唯一键冲突仍按成功处理。 */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "insert into user_department (user_id, dept_id, status) "
            + "values (:userId, :deptId, 'ENABLED') "
            + "on duplicate key update status = 'ENABLED'", nativeQuery = true)
    int upsert(@Param("userId") Long userId, @Param("deptId") Integer deptId);

    /** 锁定任意状态的关系行，供任命／加成员与移除归属共同串行化。 */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from UserDepartment r where r.userId = :userId and r.deptId = :deptId")
    Optional<UserDepartment> findByUserIdAndDeptIdForUpdate(@Param("userId") Long userId,
                                                             @Param("deptId") Integer deptId);

    /** 按用户端读取仍有效的关系摘要，按部门标识排序以保证两次读取顺序一致。 */
    @Query("""
            select new com.pandora.server.requests.UserDepartmentEntry(r.userId, r.deptId)
            from UserDepartment r
            where r.userId = :userId and r.status = :status
            order by r.deptId asc
            """)
    List<UserDepartmentEntry> findEntriesByUserId(@Param("userId") Long userId,
                                                  @Param("status") RecordStatus status);

    /** 按部门端读取仍有效的关系摘要，按用户标识排序以保证两次读取顺序一致。 */
    @Query("""
            select new com.pandora.server.requests.UserDepartmentEntry(r.userId, r.deptId)
            from UserDepartment r
            where r.deptId = :deptId and r.status = :status
            order by r.userId asc
            """)
    List<UserDepartmentEntry> findEntriesByDeptId(@Param("deptId") Integer deptId,
                                                  @Param("status") RecordStatus status);

    /** 某用户是否已有某部门的有效归属。 */
    boolean existsByUserIdAndDeptIdAndStatus(Long userId, Integer deptId, RecordStatus status);
}
