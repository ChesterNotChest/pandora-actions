package com.pandora.server.repositories;

import com.pandora.server.schema.AuthEvent;
import org.springframework.data.repository.Repository;

public interface AuthEventRepository extends Repository<AuthEvent, Long> {
    AuthEvent save(AuthEvent event);
}
