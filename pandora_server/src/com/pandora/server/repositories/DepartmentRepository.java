package com.pandora.server.repositories;

import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;

import java.util.Optional;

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

    /** 按标识读取仍有效的部门。 */
    Optional<Department> findByDeptIdAndStatus(Integer deptId, RecordStatus status);

    /** 集合读取：按名称片段过滤，只取仍有效的记录；排序与分页由调用方给出。 */
    Page<Department> findByStatusAndDeptNameContaining(RecordStatus status, String deptName, Pageable pageable);

    /** 部门数：只计未逻辑删除的记录。 */
    long countByStatus(RecordStatus status);
}
