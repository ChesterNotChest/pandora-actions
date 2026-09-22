package com.pandora.server.services;

import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDtos;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 个人日志 —— 每人每天一条，由日志条构成，并在变动后自动触发 AI 拆解与分析。
 *
 * <p><b>「日志」在这里只指个人日志</b>（Journal，亦称「个人面板」），
 * 不指程序运行日志。程序运行日志由 SLF4J 输出到文件，两套命名不混用。
 *
 * <p><b>触发是自动的</b>：日志内容产生或变更之后，服务端自行开展后续流程，
 * 不要求用户另行发起分析请求。故 {@link #save} 内部会走完
 * 「拆解 → 编辑日志条 → 分析」整条链路。
 */
@Service
public class JournalService {

    private final JournalRepository journalRepository;
    private final JournalEntryRepository journalEntryRepository;
    private final TaskRepository taskRepository;
    private final TaskUserRepository taskUserRepository;
    private final UserRepository userRepository;
    private final AiInsightService aiInsightService;
    private final PermissionService permissionService;
    private final ViewAssembler assembler;

    public JournalService(JournalRepository journalRepository,
                          JournalEntryRepository journalEntryRepository,
                          TaskRepository taskRepository,
                          TaskUserRepository taskUserRepository,
                          UserRepository userRepository,
                          AiInsightService aiInsightService,
                          PermissionService permissionService,
                          ViewAssembler assembler) {
        this.journalRepository = journalRepository;
        this.journalEntryRepository = journalEntryRepository;
        this.taskRepository = taskRepository;
        this.taskUserRepository = taskUserRepository;
        this.userRepository = userRepository;
        this.aiInsightService = aiInsightService;
        this.permissionService = permissionService;
        this.assembler = assembler;
    }

    /**
     * 保存日志 —— 新建与编辑共用。
     *
     * <p>每人每天至多一条，故服务端按「人 + 日期」决定插入还是更新，
     * 客户端不需要区分这两种情况，也不会因为重复提交而多出一条。
     *
     * <p>保存后会<b>自动</b>走完 AI 链路。链路失败即整个保存失败 ——
     * 规格要求不降级、不构建旁路，故这里没有「先存下来、稍后再分析」的退路。
     */
    @Transactional
    public JournalDtos.JournalView save(User owner, JournalDtos.SaveJournalRequest req) {
        LocalDate date = req.logDate() == null ? LocalDate.now() : req.logDate();

        Optional<Journal> existing = journalRepository.findByUserIdAndLogDate(owner.getId(), date);
        boolean isNew = existing.isEmpty();

        if (!isNew) {
            permissionService.require(owner, PermissionResource.JRNL, PermissionOp.EDIT,
                    com.pandora.server.schema.AccessTarget.ownedBy(existing.get().getUserId()),
                    "编辑该日志");
        }

        LocalDateTime now = LocalDateTime.now();
        Journal journal = existing.orElseGet(() -> {
            Journal fresh = new Journal();
            fresh.setUserId(owner.getId());
            fresh.setLogDate(date);
            fresh.setRecordStatus(RecordStatus.ACTIVE);
            fresh.setCreatedAt(now);
            return fresh;
        });

        journal.setContentToday(req.contentToday());
        journal.setContentPlan(req.contentPlan());
        journal.setUpdatedAt(now);
        Journal saved = journalRepository.save(journal);

        // 引用（@）出的任务：这里先记为本次拆解的上下文强提示。
        // 它们最终会以「日志条挂在任务下」的形式沉淀下来 —— 日志条的任务关联
        // 不可为空，故日志与任务的关联就是它的日志条所挂的那些任务。
        aiInsightService.decomposeAndAnalyze(owner, saved, isNew);

        return viewOf(owner, saved);
    }

    /** 某一天的个人日志。没有则返回空 —— 不伪造一条空的出来。 */
    @Transactional(readOnly = true)
    public Optional<JournalDtos.JournalView> byDate(User actor, Long userId, LocalDate date) {
        User target = ownerOf(actor, userId);
        return journalRepository.findByUserIdAndLogDate(target.getId(), date)
                .filter(j -> j.getRecordStatus().isActive())
                .map(j -> viewOf(target, j));
    }

    /** 历史日志，按日期倒序。 */
    @Transactional(readOnly = true)
    public List<JournalDtos.JournalSummary> history(User actor, Long userId) {
        User target = ownerOf(actor, userId);
        List<Journal> journals = journalRepository
                .findByUserIdAndRecordStatusOrderByLogDateDesc(target.getId(), RecordStatus.ACTIVE);
        if (journals.isEmpty()) {
            return List.of();
        }
        List<Long> ids = journals.stream().map(Journal::getId).toList();
        Map<Long, Long> counts = journalEntryRepository
                .findByJournalIdInAndRecordStatus(ids, RecordStatus.ACTIVE)
                .stream().collect(Collectors.groupingBy(JournalEntry::getJournalId, Collectors.counting()));

        return journals.stream().map(j -> new JournalDtos.JournalSummary(
                j.getId(),
                j.getLogDate(),
                excerpt(j.getContentToday()),
                counts.getOrDefault(j.getId(), 0L))).toList();
    }

    /**
     * 日志页要展示的「相关任务」。
     *
     * <p>口径是<b>本条日志的日志条所挂的任务</b>，去重后给出。这与展示完全一致：
     * 日志页把日志条以可展开的形式挂在对应任务之下，任务列表就是这些任务。
     */
    @Transactional(readOnly = true)
    public List<UserDtos.NamedRef> referencedTasks(Journal journal) {
        List<JournalEntry> entries = journalEntryRepository
                .findByJournalIdAndRecordStatus(journal.getId(), RecordStatus.ACTIVE);
        Set<Long> taskIds = entries.stream().map(JournalEntry::getTaskId)
                .collect(Collectors.toCollection(LinkedHashSet::new));
        if (taskIds.isEmpty()) {
            return List.of();
        }
        return taskRepository.findAll().stream()
                .filter(t -> taskIds.contains(t.getId()))
                .map(t -> new UserDtos.NamedRef(t.getId(), t.getName()))
                .toList();
    }

    /** 日志页要展示的任务清单：与当前用户相关的任务，公司任务与个人任务都出现。 */
    @Transactional(readOnly = true)
    public List<Task> tasksOf(User actor) {
        Set<Long> ids = new LinkedHashSet<>();
        taskRepository.findByCreatorIdAndRecordStatus(actor.getId(), RecordStatus.ACTIVE)
                .forEach(t -> ids.add(t.getId()));
        taskUserRepository.findByUserIdAndRecordStatus(actor.getId(), RecordStatus.ACTIVE)
                .forEach(tu -> ids.add(tu.getTaskId()));
        return taskRepository.findAll().stream()
                .filter(t -> t.getRecordStatus().isActive() && ids.contains(t.getId()))
                .sorted(Comparator.comparing(Task::getId))
                .toList();
    }

    // ── 内部 ──────────────────────────────────────────────────────

    /**
     * 日志的可见范围走 {@code jrnl} 那一列：他人查看时把 owner 作为资源归属人
     * 交给判定，而不是在此写一句「只能看自己的」。矩阵里这一列多为
     * {@code hie}（自己或下级），意味着上级是能看下级的日志的。
     */
    private User ownerOf(User actor, Long userId) {
        Long targetId = userId == null ? actor.getId() : userId;
        User target = Objects.equals(targetId, actor.getId())
                ? actor
                : requireUser(targetId);
        permissionService.require(actor, PermissionResource.JRNL, PermissionOp.VIEW,
                com.pandora.server.schema.AccessTarget.ownedBy(target.getId()), "查看该日志");
        return target;
    }

    private User requireUser(Long userId) {
        // 只用仓储按 id 取人，不引入 UserService —— UserService 已经依赖
        // JournalRepository，互相注入会形成环。
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("用户不存在"));
    }

    private JournalDtos.JournalView viewOf(User owner, Journal journal) {
        List<JournalEntry> entries = journalEntryRepository
                .findByJournalIdAndRecordStatus(journal.getId(), RecordStatus.ACTIVE);
        Map<Long, String> taskNames = taskRepository.findAll().stream()
                .collect(Collectors.toMap(Task::getId, Task::getName, (a, b) -> a));

        List<JournalDtos.JournalEntryView> entryViews = entries.stream()
                .sorted(Comparator.comparing(JournalEntry::getCreatedAt,
                        Comparator.nullsLast(Comparator.naturalOrder())))
                .map(e -> assembler.toEntryView(e, taskNames.getOrDefault(e.getTaskId(), "")))
                .toList();

        return assembler.toJournalView(journal, referencedTasks(journal), entryViews);
    }

    private String excerpt(String text) {
        if (text == null) {
            return "";
        }
        String flat = text.replaceAll("\\s+", " ").trim();
        return flat.length() <= 60 ? flat : flat.substring(0, 60) + "…";
    }
}
