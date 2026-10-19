package com.pandora.server.repositories;

import com.pandora.server.schema.TaskHome;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

public interface TaskHomeRepository extends Repository<TaskHome, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select h from TaskHome h where h.id=1 and h.disabled=false")
    TaskHome lockRoot();
}
