package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserDepartment;

import java.util.Collection;
import java.util.List;

/** 「用户 — 部门」归属的数据访问。 */
public interface UserDepartmentRepository extends LogicalRepository<UserDepartment, UserDepartment.Key> {

    List<UserDepartment> findByUserIdAndRecordStatus(Long userId, RecordStatus recordStatus);

    List<UserDepartment> findByDepartmentIdAndRecordStatus(Long departmentId, RecordStatus recordStatus);

    List<UserDepartment> findByUserIdInAndRecordStatus(Collection<Long> userIds, RecordStatus recordStatus);

    List<UserDepartment> findByDepartmentIdInAndRecordStatus(Collection<Long> departmentIds,
                                                             RecordStatus recordStatus);
}
