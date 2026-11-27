package com.pandora.server.repositories.TaskUserRepository;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import com.pandora.server.schema.TaskHomeSlot;
import org.springframework.data.repository.Repository;

import java.util.Optional;

/** task_home_slot 的窄只读单表仓储；不提供保存、更新或物理删除。 */
public interface TaskHomeSlotRepository extends Repository<TaskHomeSlot, Integer> {

    Optional<TaskHomeSlot> findById(Integer position);
}
