package com.pandora.server.repositories;

import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;

import java.util.List;
import java.util.Optional;

/** 部门的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。 */
public interface DepartmentRepository extends LogicalRepository<Department, Long> {

    List<Department> findAllByRecordStatusOrderByIdAsc(RecordStatus recordStatus);

    Optional<Department> findByNameAndRecordStatus(String name, RecordStatus recordStatus);

    List<Department> findByLeaderIdAndRecordStatus(Long leaderId, RecordStatus recordStatus);

    long countByRecordStatus(RecordStatus recordStatus);
}
