package com.pandora.server.services;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

import com.pandora.server.requests.JournalView;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

/** 日志原文的独立提交入口；报告投递发生在本事务返回之后。 */
@Service
public class JournalWriteService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateNotificationReads() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.NOTIFICATIONS);
    }
    private final JournalWriter writer;

    public JournalWriteService(JournalWriter writer) {
        this.writer = writer;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView save(UserFact actor, long creatorId, LocalDate date, String content) {
        invalidateNotificationReads();
        return writer.save(actor, creatorId, date, content);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView save(UserFact actor, long creatorId, LocalDate date, String content, List<Long> initialTagIds) {
        invalidateNotificationReads();
        return writer.save(actor, creatorId, date, content, initialTagIds);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView rewrite(UserFact actor, long id, String content) {
        invalidateNotificationReads();
        return writer.rewrite(actor, id, content);
    }
}
