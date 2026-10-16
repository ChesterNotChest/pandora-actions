package com.pandora.server.repositories;

import com.pandora.server.schema.AuthSession;
import org.springframework.data.repository.Repository;
import java.util.Optional;

public interface AuthSessionRepository extends Repository<AuthSession, String> {
    Optional<AuthSession> findById(String digest);
    AuthSession save(AuthSession session);
}
