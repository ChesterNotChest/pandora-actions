package com.pandora.server.repositories;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.User;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 用户的数据访问。<b>没有删除方法</b> —— 见 {@link LogicalRepository}。
 */
public interface UserRepository extends LogicalRepository<User, Long> {

    Optional<User> findByUsername(String username);

    List<User> findAllByRecordStatus(RecordStatus recordStatus);

    List<User> findAllByRecordStatusOrderByIdAsc(RecordStatus recordStatus);

    List<User> findAllByPosition(Position position);

    List<User> findByIdInAndRecordStatus(Collection<Long> ids, RecordStatus recordStatus);

    long countByRecordStatus(RecordStatus recordStatus);
}
