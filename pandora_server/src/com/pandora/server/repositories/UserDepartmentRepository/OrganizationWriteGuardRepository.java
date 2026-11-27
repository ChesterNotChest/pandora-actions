package com.pandora.server.repositories.UserDepartmentRepository;

import com.pandora.server.schema.OrganizationWriteGuard;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;

public interface OrganizationWriteGuardRepository extends Repository<OrganizationWriteGuard, Integer> {
    @Modifying(flushAutomatically = true)
    @Query("update OrganizationWriteGuard g set g.id = g.id where g.id = 1")
    int lock();
}
