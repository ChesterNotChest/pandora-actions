package com.pandora.server.repositories;

import com.pandora.server.schema.TaskHomeSlot;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

import java.util.List;

public interface TaskHomeSlotRepository extends Repository<TaskHomeSlot, Integer> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from TaskHomeSlot s order by s.position")
    List<TaskHomeSlot> lockOrdered();
}
