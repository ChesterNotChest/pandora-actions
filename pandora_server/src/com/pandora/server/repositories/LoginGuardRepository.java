package com.pandora.server.repositories;

import com.pandora.server.schema.LoginGuard;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;
import java.time.Instant;

public interface LoginGuardRepository extends Repository<LoginGuard, String> {
    @Modifying
    @Query(value = "insert into login_guard(guard_key,window_start,failures) values (:key,:now,0) "
            + "on duplicate key update guard_key=guard_key", nativeQuery = true)
    int ensure(@Param("key") String key, @Param("now") Instant now);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select g from LoginGuard g where g.guardKey=:key")
    LoginGuard lock(@Param("key") String key);
}
