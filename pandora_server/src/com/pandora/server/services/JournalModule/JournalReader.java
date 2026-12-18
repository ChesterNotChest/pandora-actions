package com.pandora.server.services.JournalModule;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.*;

import com.pandora.server.services.UserModule.UserFactsPort;





import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Component;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

@Component

public class JournalReader {
    private final JournalRepository journals;
    private final UserRepository authors;
    private final UserFactsPort users;
    private final JournalAccess access;
    private final BusinessDate dates;
    private final TagProjection tags;
    public JournalReader(JournalRepository journals, UserRepository authors, UserFactsPort users,
                         JournalAccess access, BusinessDate dates, TagProjection tags) {
        this.journals = journals; this.authors = authors;
        this.users = users; this.access = access; this.dates = dates;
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
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<JournalView> items = journals.page(scope, creatorId, start, end, Math.toIntExact(offset), size);
        return new PageResult<>(tags.journals(items), page, size, total, ((long) page + 1) * size >= total);
    }
    public PageResult<JournalView> recent(PermissionEvaluator.UserFact actor, long creatorId, int page, int size) {
        LocalDate today = dates.today(); return page(actor, creatorId, today.minusDays(9), today, page, size);
    }
    public List<JournalDayCount> greenWall(PermissionEvaluator.UserFact actor, LocalDate start, LocalDate end) {
        range(start, end); return journals.greenWall(access.scope(actor), start, end);
    }

    /**
     * 下级日志的只读列表：可见范围内排除本人。
     *
     * <p>日期缺省为当前业务日期及此前九个业务日，与「最近十天」口径一致；
     * 权限沿用日志查看准则，无查看权时由 {@link JournalAccess#scope} 直接拒绝。
     * 姓名与职位按页内创建人批量取，不逐条查询。
     */
    public PageResult<JournalScopeView> subordinates(PermissionEvaluator.UserFact actor,
                                                     LocalDate start, LocalDate end,
                                                     int page, int size) {
        return subordinates(actor, start, end, null, page, size);
    }
    public PageResult<JournalScopeView> subordinates(PermissionEvaluator.UserFact actor,
                                                     LocalDate start, LocalDate end, String creatorKeyword,
                                                     int page, int size) {
        if (page < 0) throw BusinessException.invalid("page", "页码不能为负数");
        if (size < 1 || size > 100) throw BusinessException.invalid("size", "每页数量须为 1 至 100");
        LocalDate today = dates.today();
        LocalDate from = start == null ? today.minusDays(9) : start;
        LocalDate to = end == null ? today : end;
        range(from, to);

        JournalRepository.Scope scope = access.scope(actor);
        String keyword = creatorKeyword == null || creatorKeyword.isBlank() ? null : creatorKeyword.strip();
        long total = keyword == null ? journals.countSubordinates(scope, actor.id(), from, to)
                : journals.countSubordinates(scope, actor.id(), from, to, keyword);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<JournalView> rows = keyword == null
                ? journals.pageSubordinates(scope, actor.id(), from, to, Math.toIntExact(offset), size)
                : journals.pageSubordinates(scope, actor.id(), from, to, keyword, Math.toIntExact(offset), size);
        rows = tags.journals(rows);
        Map<Long, User> named = authors(rows);
        List<JournalScopeView> items = rows.stream()
                .map(row -> new JournalScopeView(row.id(), row.content(), row.creatorId(),
                        named.containsKey(row.creatorId()) ? named.get(row.creatorId()).getRealName() : "",
                        named.containsKey(row.creatorId())
                                ? named.get(row.creatorId()).getPosition().label() : "",
                        row.date(), row.tags()))
                .toList();
        return new PageResult<>(items, page, size, total, ((long) page + 1) * size >= total);
    }

    /** 按页内创建人批量取在职用户；停用用户的历史日志仍保留原文，只是不再补姓名。 */
    private Map<Long, User> authors(List<JournalView> rows) {
        Set<Long> ids = rows.stream().map(JournalView::creatorId).collect(Collectors.toSet());
        Map<Long, User> byId = new HashMap<>();
        if (ids.isEmpty()) {
            return byId;
        }
        for (User user : authors.findByIdInAndStatus(ids, AccountStatus.ENABLED)) {
            byId.put(user.getId(), user);
        }
        return byId;
    }
    private static void range(LocalDate start, LocalDate end) {
        if (start == null) throw BusinessException.invalid("start", "起始日期不能为空");
        if (end == null || start.isAfter(end)) throw BusinessException.invalid("end", "结束日期须不早于起始日期");
    }
}
