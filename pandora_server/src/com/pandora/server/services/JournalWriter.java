package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import java.time.LocalDate;

/** 独立事务代理返回时原文已经提交；报告调用方不得把该事务包含到模型调用中。 */
@Service
public class JournalWriter {
    private final JournalRepository journals;
    private final UserRepository users;
    private final JournalAccess access;
    private final BusinessDate dates;
    public JournalWriter(JournalRepository journals, UserRepository users, JournalAccess access, BusinessDate dates) {
        this.journals = journals; this.users = users; this.access = access; this.dates = dates;
    }
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public JournalView save(User actor, long creatorId, LocalDate date, String content) {
        validate(content, date);
        User creator = users.lock(creatorId).orElseThrow(BusinessException::notFound);
        access.require(actor, creator, PermissionOperation.edit);
        // 取得创建人锁后读时钟，等待行锁跨越午夜也不能放行旧日期。
        if (!date.equals(dates.today())) throw BusinessException.conflict();
        Journal journal = journals.daily(creatorId, date).orElse(null);
        if (journal != null && journal.isDisabled()) throw BusinessException.conflict();
        if (journal == null) journal = journals.save(new Journal(content, creatorId, date));
        else journal.rewrite(content);
        if (!date.equals(dates.today())) throw BusinessException.conflict();
        return view(journal);
    }
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public JournalView rewrite(User actor, long id, String content) {
        Journal existing = journals.find(id).orElseThrow(BusinessException::notFound);
        // 同一事务内调用保存逻辑，仍由外层代理提交。
        return save(actor, existing.getCreatorId(), existing.getDate(), content);
    }
    private static void validate(String content, LocalDate date) {
        if (content == null || content.isBlank()) throw BusinessException.invalid("content", "原文不能为空");
        if (date == null) throw BusinessException.invalid("date", "日期不能为空");
    }
    public static JournalView view(Journal journal) {
        return new JournalView(journal.getId(), journal.getContent(), journal.getCreatorId(), journal.getDate());
    }
}
