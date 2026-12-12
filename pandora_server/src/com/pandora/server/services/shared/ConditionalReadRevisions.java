package com.pandora.server.services.shared;

import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Shared, transactional invalidation metadata for conditional list reads. */
@Component
public class ConditionalReadRevisions {
    public enum Scope {
        TASKS("tasks"), NOTIFICATIONS("notifications"), AUTHORIZATION("authorization");
        final String key;
        Scope(String key) { this.key = key; }
    }

    private final JdbcTemplate jdbc;
    public ConditionalReadRevisions(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    /** Mark a real write within its transaction; each scope advances once at commit. */
    public void mark(Scope... scopes) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()
                || !TransactionSynchronizationManager.isSynchronizationActive()
                || TransactionSynchronizationManager.isCurrentTransactionReadOnly()) {
            throw new IllegalStateException("Revision writes require a writable transaction");
        }
        Pending pending = TransactionSynchronizationManager.getSynchronizations().stream()
                .filter(Pending.class::isInstance).map(Pending.class::cast)
                .filter(p -> p.owner == this).findFirst().orElse(null);
        if (pending == null) {
            pending = new Pending(this);
            TransactionSynchronizationManager.registerSynchronization(pending);
        }
        pending.scopes.addAll(List.of(scopes));
    }

    /** Read from the current committed database view outside a long-lived snapshot. */
    public Map<String, Long> snapshot() {
        Map<String, Long> result = jdbc.query("SELECT scope, revision FROM conditional_read_revision",
                (rs, row) -> Map.entry(rs.getString(1), rs.getLong(2))).stream()
                .collect(Collectors.toUnmodifiableMap(Map.Entry::getKey, Map.Entry::getValue));
        if (result.size() != Scope.values().length) {
            throw new IllegalStateException("Incomplete conditional read revisions");
        }
        return result;
    }

    private static final class Pending implements TransactionSynchronization {
        private final ConditionalReadRevisions owner;
        private final EnumSet<Scope> scopes = EnumSet.noneOf(Scope.class);
        Pending(ConditionalReadRevisions owner) { this.owner = owner; }
        @Override public void beforeCommit(boolean readOnly) {
            for (Scope scope : scopes) {
                if (owner.jdbc.update("UPDATE conditional_read_revision SET revision=revision+1 WHERE scope=?", scope.key) != 1) {
                    throw new IllegalStateException("Missing revision scope: " + scope.key);
                }
            }
        }
    }
}
