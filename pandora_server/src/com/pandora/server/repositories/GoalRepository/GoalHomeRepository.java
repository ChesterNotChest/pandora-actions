package com.pandora.server.repositories.GoalRepository;

import com.pandora.server.repositories.*;

import com.pandora.server.schema.GoalHome;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.Repository;

public interface GoalHomeRepository extends Repository<GoalHome, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select h from GoalHome h where h.id=1 and h.disabled=false")
    GoalHome lockRoot();
    @Query("select h from GoalHome h where h.id=1 and h.disabled=false")
    GoalHome root();
}
