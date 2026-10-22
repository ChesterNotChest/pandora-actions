package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import java.time.LocalDate;

/** 独立事务代理返回时原文已经提交；报告调用方不得把该事务包含到模型调用中。 */
@Service
public class JournalWriter {
    private final JournalRepository journals;
    private final UserFactsPort users;
    private final JournalAccess access;
    private final BusinessDate dates;
    public JournalWriter(JournalRepository journals, UserFactsPort users, JournalAccess access, BusinessDate dates) {
        this.journals = journals; this.users = users; this.access = access; this.dates = dates;
    }
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public JournalView save(PermissionEvaluator.UserFact actor, long creatorId, LocalDate date, String content) {
        validate(content, date);
        PermissionEvaluator.UserFact creator = users.find(creatorId).orElseThrow(BusinessException::notFound);
        access.require(actor, creator, PermissionOperation.edit);
        // 写入前、行锁后及变更后复核窗口；跨零点且移出窗口时回滚。
        requireEditable(date);
        // 先记录本次写入前是否已有有效日志：今天新建一条日志时若跨过零点，
        // 该行在锁后仍位于近三天窗口内，但“新建”已不属于当前业务日。
        var existing = journals.daily(creatorId, date);
        boolean existedActive = existing.filter(j -> !j.isDisabled()).isPresent();
        if (!date.equals(dates.today()) && !existedActive) throw BusinessException.conflict();
        Journal journal = journals.lockOrCreate(creatorId, date, content);
        requireEditable(date);
        if (!date.equals(dates.today()) && (!existedActive || journal.isDisabled())) {
            throw BusinessException.conflict();
        }
        journal.restore(content);
        requireEditable(date);
        if (!date.equals(dates.today()) && !existedActive) throw BusinessException.conflict();
        return view(journal);
    }
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public JournalView rewrite(PermissionEvaluator.UserFact actor, long id, String content) {
        Journal existing = journals.find(id).orElseThrow(BusinessException::notFound);
        // 同一事务内调用保存逻辑，仍由外层代理提交。
        return save(actor, existing.getCreatorId(), existing.getDate(), content);
    }
    private void requireEditable(LocalDate date) {
        LocalDate today = dates.today();
        if (date.isAfter(today) || date.isBefore(today.minusDays(2))) throw BusinessException.conflict();
    }
    private static void validate(String content, LocalDate date) {
        if (content == null || content.isBlank()) throw BusinessException.invalid("content", "原文不能为空");
        if (date == null) throw BusinessException.invalid("date", "日期不能为空");
    }
    public static JournalView view(Journal journal) {
        return new JournalView(journal.getId(), journal.getContent(), journal.getCreatorId(), journal.getDate());
    }
}
