package com.pandora.server.services;

import com.pandora.server.repositories.*;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDate;
import java.util.List;

@Service
@Transactional(readOnly = true)
public class JournalReader {
    private final JournalRepository journals;
    private final UserFactsPort users;
    private final JournalAccess access;
    private final BusinessDate dates;
    private final TagProjection tags;
    public JournalReader(JournalRepository journals, UserFactsPort users, JournalAccess access, BusinessDate dates, TagProjection tags) {
        this.journals = journals; this.users = users; this.access = access; this.dates = dates;
        this.tags = tags;
    }
    public JournalView get(PermissionEvaluator.UserFact actor, long id) {
        Journal journal = journals.find(id).orElseThrow(BusinessException::notFound);
        access.require(actor, users.find(journal.getCreatorId()).orElseThrow(BusinessException::notFound), PermissionOperation.view);
        return tags.journals(List.of(JournalWriter.view(journal))).get(0);
    }
    public PageResult<JournalView> page(PermissionEvaluator.UserFact actor, long creatorId, LocalDate start, LocalDate end, int page, int size) {
        range(start, end);
        if (page < 0) throw BusinessException.invalid("page", "页码不能为负数");
        if (size < 1 || size > 100) throw BusinessException.invalid("size", "每页数量须为 1 至 100");
        PermissionEvaluator.UserFact creator = users.find(creatorId).orElseThrow(BusinessException::notFound);
        access.require(actor, creator, PermissionOperation.view);
        JournalRepository.Scope scope = access.scope(actor);
        long total = journals.count(scope, creatorId, start, end);
        long offset = (long) page * size;
        List<JournalView> items = offset >= total ? List.of()
                : journals.page(scope, creatorId, start, end, Math.toIntExact(offset), size);
        return new PageResult<>(tags.journals(items), page, size, total, ((long) page + 1) * size >= total);
    }
    public PageResult<JournalView> recent(PermissionEvaluator.UserFact actor, long creatorId, int page, int size) {
        LocalDate today = dates.today(); return page(actor, creatorId, today.minusDays(9), today, page, size);
    }
    public List<JournalDayCount> greenWall(PermissionEvaluator.UserFact actor, LocalDate start, LocalDate end) {
        range(start, end); return journals.greenWall(access.scope(actor), start, end);
    }
    private static void range(LocalDate start, LocalDate end) {
        if (start == null) throw BusinessException.invalid("start", "起始日期不能为空");
        if (end == null || start.isAfter(end)) throw BusinessException.invalid("end", "结束日期须不早于起始日期");
    }
}
