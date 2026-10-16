package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;
import org.springframework.data.repository.Repository;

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
    Optional<UserDepartment> findByUserIdAndDeptId(Integer userId, Integer deptId);

    /** 按用户端读取仍有效的关系集合。 */
    List<UserDepartment> findByUserIdAndStatus(Integer userId, RecordStatus status);

    /** 按部门端读取仍有效的关系集合。 */
    List<UserDepartment> findByDeptIdAndStatus(Integer deptId, RecordStatus status);

    /** 某用户是否已有某部门的有效归属。 */
    boolean existsByUserIdAndDeptIdAndStatus(Integer userId, Integer deptId, RecordStatus status);
}
