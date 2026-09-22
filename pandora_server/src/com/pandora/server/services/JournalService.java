package com.pandora.server.services;

import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.JournalTaskRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.JournalTask;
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
    private final JournalTaskRepository journalTaskRepository;
    private final TaskRepository taskRepository;
    private final TaskUserRepository taskUserRepository;
    private final UserRepository userRepository;
    private final AiInsightService aiInsightService;
    private final PermissionService permissionService;
    private final ViewAssembler assembler;

    public JournalService(JournalRepository journalRepository,
                          JournalEntryRepository journalEntryRepository,
                          JournalTaskRepository journalTaskRepository,
                          TaskRepository taskRepository,
                          TaskUserRepository taskUserRepository,
                          UserRepository userRepository,
                          AiInsightService aiInsightService,
                          PermissionService permissionService,
                          ViewAssembler assembler) {
        this.journalRepository = journalRepository;
        this.journalEntryRepository = journalEntryRepository;
        this.journalTaskRepository = journalTaskRepository;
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

        // 引用（@）出的任务落库 —— 先落库，再拆解：拆解拿它们当上下文之一
        // （见 ai-insight 的「拆解时自动提供上下文」）。
        //
        // 【为什么必须独立落库，而不是留在拆解结果里】
        //   引用是用户的动作，拆解是模型的结果。用户勾了一项任务而模型没为它
        //   产出日志条时，若关联只能由日志条反推，这项任务就会从日志里消失，
        //   二次编辑时勾选也一并丢失。规格要求的是「该任务被加入当天日志，
        //   且仍与原任务保持关联」—— 关联是存下来的，不是每次算出来的。
        linkReferencedTasks(saved.getId(), req.taskIds(), now);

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
     * 日志页要展示的「引用任务」—— 本条日志引用（@）到的任务。
     *
     * <p>口径是<b>关联表里这条日志引用了哪些任务</b>，而不是它的日志条挂了
     * 哪些任务。两者不是一回事：引用是用户勾的，日志条是模型拆出来的。按日志条
     * 反推的话，用户勾了而模型没提到的任务会在重进这条日志时凭空消失。
     *
     * <p>任务本身已停用（逻辑删除）的不再列出：它在别处也已不可见，留在这张
     * 卡片上只会是一条取不到名字的死链。「已关闭」是任务的状态而非删除，
     * 照常列出。
     */
    @Transactional(readOnly = true)
    public List<UserDtos.NamedRef> referencedTasks(Journal journal) {
        List<Long> taskIds = journalTaskRepository
                .findByJournalIdAndRecordStatus(journal.getId(), RecordStatus.ACTIVE)
                .stream().map(JournalTask::getTaskId).toList();
        if (taskIds.isEmpty()) {
            return List.of();
        }
        return taskRepository.findAll().stream()
                .filter(t -> t.getRecordStatus().isActive() && taskIds.contains(t.getId()))
                .sorted(Comparator.comparing(Task::getId))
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
     * 维护本条日志的引用任务。
     *
     * <p>请求里的 {@code taskIds} 是<b>这条日志此刻引用着的全部任务</b>，
     * 不是增量 —— 与两个内容字段一样，保存提交的是整条日志的状态。故：
     * <ul>
     *   <li>在集合里而表里没有 → 新增一条 ACTIVE 的关联</li>
     *   <li>在集合里而表里是 DISABLED → 置回 ACTIVE（重新勾上）</li>
     *   <li>不在集合里而表里是 ACTIVE → 置为 DISABLED（编辑时勾掉的，
     *       正是靠这一步生效）</li>
     * </ul>
     * 第三种的记录不删行，只改标记 —— 全系统只做逻辑删除。
     *
     * <p>{@code taskIds} 为 null 按空集处理：既然两个内容字段为空即清空，
     * 关联也照此办理，不另立一套「null 表示不改」的口径。
     *
     * <p>取不到的任务（不存在、或已停用）<b>跳过不建关联</b>：规格说的是
     * 「引用一个<b>已有</b>任务」，关联表里不该留下悬挂行。跳过的后果是可
     * 见的 —— 返回的 {@code referencedTasks} 就是服务端认定的那一份。
     */
    private void linkReferencedTasks(Long journalId, List<Long> taskIds, LocalDateTime now) {
        Set<Long> desired = taskIds == null
                ? Set.of()
                : taskIds.stream().filter(Objects::nonNull)
                        .collect(Collectors.toCollection(LinkedHashSet::new));

        // 能关联的只有真实存在且未停用的任务。
        Set<Long> linkable = taskRepository.findAll().stream()
                .filter(t -> t.getRecordStatus().isActive())
                .map(Task::getId)
                .collect(Collectors.toSet());

        for (JournalTask link : journalTaskRepository
                .findByJournalIdAndRecordStatus(journalId, RecordStatus.ACTIVE)) {
            if (!desired.contains(link.getTaskId())) {
                link.setRecordStatus(RecordStatus.DISABLED);   // 勾掉：解除引用，行还在
                link.setUpdatedAt(now);
                journalTaskRepository.save(link);
            }
        }

        for (Long taskId : desired) {
            if (!linkable.contains(taskId)) {
                continue;
            }
            JournalTask link = journalTaskRepository
                    .findById(new JournalTask.Key(journalId, taskId))
                    .orElseGet(() -> {
                        JournalTask fresh = new JournalTask(journalId, taskId);
                        fresh.setCreatedAt(now);
                        return fresh;
                    });
            link.setRecordStatus(RecordStatus.ACTIVE);   // 新增，或把勾回来的置回 ACTIVE
            link.setUpdatedAt(now);
            journalTaskRepository.save(link);
        }
    }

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
