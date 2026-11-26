package com.pandora.server.tests.UserTest;
import com.pandora.server.repositories.UserRepository.AuthSessionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;



import com.pandora.server.schema.AuthSession;

import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/** 会话仓储的内存实现；只用于服务层测试，不替代生产仓储。 */
public class InMemoryAuthSessionRepository implements AuthSessionRepository {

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

    @Override
    public synchronized Optional<AuthSession> findFirstByRefreshDigestOrderByIssuedAtAscTokenDigestAsc(
            String refreshDigest) {
        return byDigest.values().stream()
                .filter(session -> refreshDigest.equals(session.getRefreshDigest()))
                .min(Comparator.comparing(AuthSession::getIssuedAt)
                        .thenComparing(AuthSession::getTokenDigest));
    }

    @Override
    public synchronized boolean existsByRefreshDigestAndRevokedTrue(String refreshDigest) {
        return byDigest.values().stream()
                .anyMatch(session -> refreshDigest.equals(session.getRefreshDigest())
                        && session.isRevoked());
    }

    @Override
    public synchronized int revokeFamily(String refreshDigest) {
        int changed = 0;
        for (AuthSession session : byDigest.values()) {
            if (refreshDigest.equals(session.getRefreshDigest()) && !session.isRevoked()) {
                session.revoke();
                changed++;
            }
        }
        return changed;
    }

    public int size() {
        return byDigest.size();
    }
}
