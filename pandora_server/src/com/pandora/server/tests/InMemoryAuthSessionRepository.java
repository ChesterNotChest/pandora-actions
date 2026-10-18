package com.pandora.server.tests;

import com.pandora.server.repositories.AuthSessionRepository;
import com.pandora.server.schema.AuthSession;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/** 会话仓储的内存实现；只用于服务层测试，不替代生产仓储。 */
class InMemoryAuthSessionRepository implements AuthSessionRepository {

    private final Map<String, AuthSession> byDigest = new LinkedHashMap<>();

    @Override
    public Optional<AuthSession> findById(String tokenDigest) {
        return Optional.ofNullable(byDigest.get(tokenDigest));
    }

    @Override
    public AuthSession save(AuthSession session) {
        byDigest.put(session.getTokenDigest(), session);
        return session;
    }

    @Override
    public int revoke(String tokenDigest) {
        AuthSession session = byDigest.get(tokenDigest);
        if (session == null || session.isRevoked()) {
            return 0;
        }
        session.revoke();
        return 1;
    }

    @Override
    public int revokeAllOf(Long userId) {
        int changed = 0;
        for (AuthSession session : byDigest.values()) {
            if (session.getUserId().equals(userId) && !session.isRevoked()) {
                session.revoke();
                changed++;
            }
        }
        return changed;
    }

    int size() {
        return byDigest.size();
    }
}
