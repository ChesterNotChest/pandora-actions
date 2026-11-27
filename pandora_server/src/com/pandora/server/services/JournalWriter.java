package com.pandora.server.services;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Tag;

/**
 * 日志写入的事务边界。
 *
 * <p>创建窗口：今天可新建，昨天、前天只允许在缺失时补写。已存在日志一律按
 * 「新建后 24 小时内」判定可否编辑，与业务日期和是否补写无关；补写只影响创建，
 * 创建后同样享有 24 小时编辑窗口。同一创建人的写入先经用户生命周期行锁串行化，
 * 再用日志行锁/唯一约束兜底；新建仍按业务日复核跨日窗口。
 *
 * <p>{@code initialTagIds} 只在确实创建新日志时生效，并在同一事务内写日志行、正文
 * 引用与有序标签关系。审计追加也在同一事务内；追加失败会让日志写入回滚。
 */
@Service
public class JournalWriter {

    private final JournalRepository journals;
    private final UserFactsPort users;
    private final JournalAccess access;
    private final BusinessDate dates;
    private final UserLifecycleLockPort lifecycleLock;
    private final TagRepository tags;
    private final TagTargetRepository tagTargets;
    private final AdminAuditRecorder audit;

    /**
     * 既有单元测试的直接构造入口：使用空锁与 no-op 审计，不用于生产装配。
     */
    @Deprecated
    public JournalWriter(JournalRepository journals, UserFactsPort users, JournalAccess access, BusinessDate dates) {
        this(journals, users, access, dates, id -> { }, null, null, AdminAuditRecorder.NOOP);
    }

    @Autowired
    public JournalWriter(JournalRepository journals,
                         UserFactsPort users,
                         JournalAccess access,
                         BusinessDate dates,
                         UserLifecycleLockPort lifecycleLock,
                         TagRepository tags,
                         TagTargetRepository tagTargets,
                         AdminAuditRecorder audit) {
        this.journals = journals;
        this.users = users;
        this.access = access;
        this.dates = dates;
        this.lifecycleLock = lifecycleLock;
        this.tags = tags;
        this.tagTargets = tagTargets;
        this.audit = audit;
    }

    /** 旧客户端入口：省略初始标签等价于不设置初始标签，不清空已有关系。 */
    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView save(PermissionEvaluator.UserFact actor, long creatorId,
                            LocalDate date, String content) {
        return save(actor, creatorId, date, content, null);
    }

    /**
     * 创建或更新一条日志。
     *
     * <p>创建路径先锁创建人用户行，再以数据库当前读判断是否已有记录。不能使用
     * “插入或更新”合并语义，因为并发后到者必须看到首条已存在并返回 409。
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView save(PermissionEvaluator.UserFact actor, long creatorId,
                            LocalDate date, String content, List<Long> initialTagIds) {
        return saveInternal(actor, creatorId, date, content, initialTagIds, null);
    }

    /**
     * 共用写入实现。
     *
     * <p>{@code knownExistingId} 只由 {@link #rewrite} 传入：那里已经按 id 读取过现有
     * 日志，失败审计需要沿用它的 UPDATE 意图和真实目标 id，但不能为了审计再查一次
     * 敏感正文。日更/首次补写入口传 null，首次缺失仍按 CREATE/BACKFILL 记录。
     */
    private JournalView saveInternal(PermissionEvaluator.UserFact actor, long creatorId,
                                     LocalDate date, String content, List<Long> initialTagIds,
                                     Long knownExistingId) {
        boolean[] existingFlag = {knownExistingId != null};
        Long[] targetId = {knownExistingId};
        AuditSnapshot beforeFailure = AuditSnapshot.empty();
        try {
            // 仅用于失败审计意图：无正文身份事实先于 validate/access，已存在行
            // 即使被 403 或参数校验拒绝也记 UPDATE + 真实 id；不参与授权。
            if (knownExistingId == null && date != null) {
                try {
                    Long existingId = journals.findDailyIdentity(creatorId, date).orElse(null);
                    if (existingId != null) {
                        existingFlag[0] = true;
                        targetId[0] = existingId;
                    }
                } catch (RuntimeException ignored) {
                    // 审计身份预读失败不能改变原业务错误或授权结论。
                }
            }
            validate(content, date);
            PermissionEvaluator.UserFact creator = users.find(creatorId)
                    .orElseThrow(BusinessException::notFound);
            // 初始标签不参与授权：日志创建/写入资格必须先满足。
            access.require(actor, creator, PermissionOperation.edit);

            lifecycleLock.lock(creatorId);
            // 等待用户锁期间，创建人可能被停用/改职位；这里用绕过一级缓存的当前读，
            // 不能只重复 find（JPA 可能仍返回锁前加载的旧 entity）。
            PermissionEvaluator.UserFact lockedCreator = users.findFresh(creatorId)
                    .orElseThrow(BusinessException::notFound);
            PermissionEvaluator.UserFact lockedActor = users.findFresh(actor.id())
                    .orElseThrow(() -> new BusinessException("UNAUTHENTICATED", 401,
                            "身份验证失败，请重新登录"));
            access.require(lockedActor, lockedCreator, PermissionOperation.edit);
            // 已有日志只按「新建后 24 小时」判定，创建窗口只在确实要新建时校验。
            Journal existing = journals.lockDaily(creatorId, date).orElse(null);
            if (existing != null) {
                existingFlag[0] = true;
                targetId[0] = existing.getId();
                beforeFailure = AuditSnapshots.journal(existing, null, null);
                if (knownExistingId != null && !knownExistingId.equals(existing.getId())) {
                    throw BusinessException.conflict();
                }
                // 历史日期的 daily 请求代表首次补写；更新必须携带已知日志 id。
                if (knownExistingId == null && !date.equals(dates.today())) {
                    throw BusinessException.conflict();
                }
                return update(actor, existing, date, content, initialTagIds);
            }
            if (knownExistingId != null) {
                throw BusinessException.conflict();
            }
            return create(actor, creatorId, date, content, initialTagIds);
        } catch (RuntimeException ex) {
            // 更新已存在的今日日志失败时动作码为 UPDATE；创建/补写失败时目标 id
            // 保持为空，绝不把事务里生成后又会回滚的 id 写进审计。
            AuditAction action = existingFlag[0]
                    ? AuditAction.JOURNAL_UPDATE
                    : failureAction(date);
            audit.failure(AuditEvent.failure(actor.id(), action, targetId[0], beforeFailure), ex);
            throw ex;
        }
    }

    /**
     * 按日志标识重写：不具备今天编辑资格时冲突，不把修改降级成历史补写。
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW, isolation = Isolation.READ_COMMITTED)
    public JournalView rewrite(PermissionEvaluator.UserFact actor, long id, String content) {
        final Journal existing;
        try {
            existing = journals.find(id).orElseThrow(BusinessException::notFound);
        } catch (RuntimeException ex) {
            // 首次查找也属于已认证 UPDATE；仅使用请求已知信息，不为审计补读正文。
            audit.failure(AuditEvent.failure(actor.id(), AuditAction.JOURNAL_UPDATE, id, AuditSnapshot.empty()), ex);
            throw ex;
        }
        // 已按 id 读到现有行：把它作为失败审计的 UPDATE 身份传入，不再查第二遍正文。
        // 共用写入自行处理失败；不要包进上述 catch，避免同一错误重复登记。
        return saveInternal(actor, existing.getCreatorId(), existing.getDate(), content, null,
                existing.getId());
    }

    private JournalView update(PermissionEvaluator.UserFact actor, Journal journal,
                               LocalDate date, String content, List<Long> initialTagIds) {
        if (journal.isDisabled()) {
            throw BusinessException.conflict();
        }
        if (initialTagIds != null && !initialTagIds.isEmpty()) {
            // 已存在日志不接受“创建时初始标签”；旧客户端省略或空数组保持既有标签。
            throw BusinessException.conflict();
        }
        requireEditable(journal);
        AuditSnapshot before = AuditSnapshots.journal(journal, null, null);
        journal.rewrite(content);
        // 提交前再次校验创建后的编辑窗口，过期时整体回滚。
        requireEditable(journal);
        AuditSnapshot after = AuditSnapshots.journal(journal, null, null);
        audit.record(actor.id(), AuditAction.JOURNAL_UPDATE, journal.getId(), before, after);
        registerCommitCheck(() -> requireEditable(journal),
                AuditEvent.failure(actor.id(), AuditAction.JOURNAL_UPDATE, journal.getId(), before));
        return viewWithTags(journal);
    }

    private JournalView create(PermissionEvaluator.UserFact actor, long creatorId,
                               LocalDate date, String content, List<Long> initialTagIds) {
        requireCreateWindow(date);
        List<Tag> selected = validateInitialTags(initialTagIds);
        requireCreateWindow(date);

        Journal journal = new Journal(content, creatorId, date, dates.now());
        try {
            journals.save(journal);
        } catch (DataIntegrityViolationException duplicate) {
            // 唯一约束是并发补写的最后防线；后到者不得覆盖首份正文或标签。
            throw BusinessException.conflict();
        }

        if (!selected.isEmpty()) {
            for (int index = 0; index < selected.size(); index++) {
                tagTargets.save(new TagTarget(selected.get(index).getId(), TargetType.JOURNAL,
                        journal.getId(), index + 1L));
            }
        }
        requireCreateWindow(date);

        AuditAction action = JournalAccess.isToday(date, dates.today())
                ? AuditAction.JOURNAL_CREATE
                : AuditAction.JOURNAL_BACKFILL;
        AuditSnapshot after = AuditSnapshots.journal(journal, selected.size(), null);
        audit.record(actor.id(), action, journal.getId(), AuditSnapshot.empty(), after);
        // 创建事务若在提交前跨出窗口而回滚，目标 id 也随之失效，失败记录不得伪造它。
        registerCommitCheck(() -> requireCreateWindow(date),
                AuditEvent.failure(actor.id(), action, null, AuditSnapshot.empty()));
        return viewWithTags(journal);
    }

    /** 失败时尚未读取记录：按目标日期选择创建或补写动作，不猜更新。 */
    private AuditAction failureAction(LocalDate date) {
        if (date == null) {
            return AuditAction.JOURNAL_CREATE;
        }
        return JournalAccess.isToday(date, dates.today())
                ? AuditAction.JOURNAL_CREATE
                : AuditAction.JOURNAL_BACKFILL;
    }

    private void requireCreateWindow(LocalDate date) {
        if (!JournalAccess.withinBackfillWindow(date, dates.today())) {
            throw BusinessException.conflict();
        }
    }

    /** 编辑窗口：新建后 24 小时内；与业务日期、是否补写无关。 */
    private void requireEditable(Journal journal) {
        if (!JournalAccess.isEditable(journal.getCreatedAt(), dates.now())) {
            throw BusinessException.conflict();
        }
    }

    /**
     * 在事务真正提交前再复核一次业务日状态。跨日发生在最后一次显式检查与提交之间时，
     * 整次写入仍回滚，不会把更新降级为补写或写出窗口外的新日志。
     */
    private void registerCommitCheck(Runnable check, AuditEvent failure) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void beforeCommit(boolean readOnly) {
                try {
                    check.run();
                } catch (RuntimeException ex) {
                    // 提交前跨日复核失败也属于已认证业务写失败；先登记失败意图，
                    // 原异常继续抛出以回滚业务。
                    audit.failure(failure, ex);
                    throw ex;
                }
            }
        });
    }

    /**
     * 校验并去重初始标签，保持首次出现顺序。
     *
     * <p>标签目录对所有已登录用户开放；这里只校验存在/启用与重复项，不授予标签管理
     * 或日志写入权限，也不创建标签。失败发生在日志行落库之前。
     */
    private List<Tag> validateInitialTags(List<Long> initialTagIds) {
        if (initialTagIds == null || initialTagIds.isEmpty()) {
            return List.of();
        }
        if (tags == null || tagTargets == null) {
            throw new IllegalStateException("初始标签需要标签仓储");
        }
        LinkedHashSet<Long> ordered = new LinkedHashSet<>();
        for (Long id : initialTagIds) {
            if (id == null || id <= 0) {
                throw BusinessException.invalid("initialTagIds", "初始标签标识必须为正整数");
            }
            ordered.add(id);
        }
        Map<Long, Tag> found = new LinkedHashMap<>();
        for (Tag tag : tags.findEnabledByIds(ordered)) {
            found.put(tag.getId(), tag);
        }
        if (found.size() != ordered.size()) {
            throw BusinessException.invalid("initialTagIds", "初始标签不存在或已停用");
        }
        List<Tag> selected = new ArrayList<>(ordered.size());
        for (Long id : ordered) {
            selected.add(found.get(id));
        }
        return List.copyOf(selected);
    }

    private JournalView viewWithTags(Journal journal) {
        List<TagView> selected = List.of();
        if (tags != null && tagTargets != null) {
            tags.flush();
            selected = tagTargets.forTargets(TargetType.JOURNAL, List.of(journal.getId()))
                    .getOrDefault(journal.getId(), List.of());
        }
        return new JournalView(journal.getId(), journal.getContent(),
                journal.getCreatorId(), journal.getDate(), selected, journal.getCreatedAt());
    }

    private static void validate(String content, LocalDate date) {
        if (content == null || content.isBlank()) {
            throw BusinessException.invalid("content", "原文不能为空");
        }
        if (date == null) {
            throw BusinessException.invalid("date", "日期不能为空");
        }
    }

    public static JournalView view(Journal journal) {
        return new JournalView(journal.getId(), journal.getContent(), journal.getCreatorId(),
                journal.getDate(), journal.getCreatedAt());
    }
}
