package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;

import java.util.List;
import java.util.Optional;

/**
 * 团队的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。
 *
 * <p>注意本接口<b>没有也不会有</b>「按部门查团队」的方法：团队不持部门字段，
 * 一个团队归属哪个部门由该团队负责人的所属部门推导。按部门找团队要走
 * 「负责人 → 该负责人的部门」这条路，见 {@code OrgService}。
 */
public interface TeamRepository extends LogicalRepository<Team, Long> {

    List<Team> findAllByRecordStatusOrderByIdAsc(RecordStatus recordStatus);

    Optional<Team> findByNameAndRecordStatus(String name, RecordStatus recordStatus);

    List<Team> findByLeaderIdAndRecordStatus(Long leaderId, RecordStatus recordStatus);

    long countByRecordStatus(RecordStatus recordStatus);
}
