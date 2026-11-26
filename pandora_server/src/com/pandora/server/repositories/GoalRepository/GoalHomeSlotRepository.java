package com.pandora.server.repositories.GoalRepository;

import com.pandora.server.repositories.*;

import com.pandora.server.schema.GoalHomeSlot;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import java.util.List;

public interface GoalHomeSlotRepository extends Repository<GoalHomeSlot, Integer> {
    @Query("select s from GoalHomeSlot s order by s.position")
    List<GoalHomeSlot> ordered();
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from GoalHomeSlot s order by s.position")
    List<GoalHomeSlot> lockOrdered();
}
