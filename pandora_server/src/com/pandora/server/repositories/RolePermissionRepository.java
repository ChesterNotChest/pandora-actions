package com.pandora.server.repositories;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;

import java.util.List;

/**
 * 权限配置的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。
 *
 * <p>这是权限判定的唯一来源。判定侧只读它，不读任何写死的分支。
 */
public interface RolePermissionRepository extends LogicalRepository<RolePermission, Long> {

    List<RolePermission> findByPositionAndRecordStatus(Position position, RecordStatus recordStatus);

    List<RolePermission> findAllByRecordStatus(RecordStatus recordStatus);
}
