package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserTeam;

import java.util.Collection;
import java.util.List;

/** 「用户 — 团队」归属的数据访问。 */
public interface UserTeamRepository extends LogicalRepository<UserTeam, UserTeam.Key> {

    List<UserTeam> findByUserIdAndRecordStatus(Long userId, RecordStatus recordStatus);

    List<UserTeam> findByTeamIdAndRecordStatus(Long teamId, RecordStatus recordStatus);

    List<UserTeam> findByUserIdInAndRecordStatus(Collection<Long> userIds, RecordStatus recordStatus);

    List<UserTeam> findByTeamIdInAndRecordStatus(Collection<Long> teamIds, RecordStatus recordStatus);
}
