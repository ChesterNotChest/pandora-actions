package com.pandora.server.services;
import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.shared.BusinessException;



import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.data.domain.PageRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.Clock;
import java.util.*;

@Service
@Transactional
public class GoalService {
    private final GoalRepository goals;
    private final GoalHomeRepository homes;
    private final GoalHomeSlotRepository slots;
    private final PermissionService permissions;
    private final Clock clock;
    private final AdminAuditRecorder audit;
    private final UserFacts users;

    /**
     * 生产与测试统一装配：用户事实是创建者存在性校验的必需依赖，
     * 不提供省略该依赖的构造路径，避免绕过服务层校验。
     */
    @Autowired
    public GoalService(GoalRepository goals, GoalHomeRepository homes, GoalHomeSlotRepository slots,
                       PermissionService permissions, Clock clock, AdminAuditRecorder audit,
                       UserFacts users) {
        this.goals = goals; this.homes = homes; this.slots = slots;
        this.permissions = permissions; this.clock = clock; this.audit = audit;
        this.users = java.util.Objects.requireNonNull(users, "users");
    }
    private void require(PermissionEvaluator.UserFact actor, PermissionOperation operation) {
        permissions.require(actor, operation,
                PermissionResource.goal, new PermissionEvaluator.ResourceFacts(null, List.of()));
    }
    private void requireExistingCreator(PermissionEvaluator.UserFact actor) {
        if (!users.exists(actor.id())) {
            throw BusinessException.notFound();
        }
    }
    private static GoalView view(Goal goal) {
        return new GoalView(goal.getId(), goal.getContent(), goal.getCreatorId(), goal.getEditedAt(), goal.getState());
    }
    private static void content(String content) {
        if (content == null || content.isBlank()) throw BusinessException.invalid("content", "原文不能为空");
    }
    private java.time.Instant now() {
        return clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
    }
    @Transactional(readOnly = true)
    public GoalView get(PermissionEvaluator.UserFact actor, long id) {
        require(actor, PermissionOperation.view);
        return view(goals.findActive(id).orElseThrow(BusinessException::notFound));
    }
    @Transactional(readOnly = true)
    public PageResult<GoalView> page(PermissionEvaluator.UserFact actor, GoalState state, int page, int size) {
        require(actor, PermissionOperation.view);
        if (page < 0) throw BusinessException.invalid("page", "页码不能为负数");
        if (size < 1 || size > 100) throw BusinessException.invalid("size", "每页数量须为 1 至 100");
        long total = goals.countActive(state);
        long offset = (long) page * size;
        if (offset >= total || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<GoalView> items = goals.page(state, PageRequest.of(page, size));
        return new PageResult<>(items, page, size, total,
                ((long) page + 1) * size >= total);
    }
    @Transactional(readOnly = true)
    public long count(PermissionEvaluator.UserFact actor) {
        require(actor, PermissionOperation.view); return goals.countActive(null);
    }
    public GoalView create(PermissionEvaluator.UserFact actor, String content) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.GOAL_CREATE, null, AuditSnapshot.empty());
        try {
            require(actor, PermissionOperation.edit);
            requireExistingCreator(actor);
            content(content);
            Goal saved = goals.save(new Goal(content, actor.id(), now()));
            audit.record(actor.id(), AuditAction.GOAL_CREATE, saved.getId(),
                    AuditSnapshot.empty(), AuditSnapshots.goal(saved));
            return view(saved);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    public GoalView edit(PermissionEvaluator.UserFact actor, long id, String content) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.GOAL_UPDATE, id, AuditSnapshot.empty());
        try {
            require(actor, PermissionOperation.edit); content(content);
            Goal goal = goals.lockActive(id).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.goal(goal);
            failure = failure.withBefore(before);
            goal.edit(content, now());
            audit.record(actor.id(), AuditAction.GOAL_UPDATE, id,
                    before, AuditSnapshots.goal(goal));
            return view(goal);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    private GoalHome lock(long revision) {
        GoalHome home = homes.lockRoot();
        if (home == null) throw new IllegalStateException("主页配置根缺失");
        if (revision != home.getRevision()) throw BusinessException.conflict();
        return home;
    }
    public GoalView archive(PermissionEvaluator.UserFact actor, long id, long revision) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.GOAL_ARCHIVE, id, AuditSnapshot.empty());
        try {
            require(actor, PermissionOperation.edit);
            GoalHome home = lock(revision);
            Goal goal = goals.lockActive(id).orElseThrow(BusinessException::notFound);
            if (goal.getState() != GoalState.IN_PROGRESS) throw BusinessException.conflict();
            AuditSnapshot before = AuditSnapshots.goal(goal);
            failure = failure.withBefore(before);
            goal.archive(now()); remove(id); home.advance();
            audit.record(actor.id(), AuditAction.GOAL_ARCHIVE, id,
                    before, AuditSnapshots.goal(goal));
            return view(goal);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    public void disable(PermissionEvaluator.UserFact actor, long id, long revision) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.GOAL_DISABLE, id, AuditSnapshot.empty());
        try {
            require(actor, PermissionOperation.edit);
            GoalHome home = lock(revision);
            Goal goal = goals.lockActive(id).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.goal(goal);
            failure = failure.withBefore(before);
            goal.disable(now()); remove(id); home.advance();
            audit.record(actor.id(), AuditAction.GOAL_DISABLE, id,
                    before, AuditSnapshots.goal(goal));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    private void remove(long id) {
        List<GoalHomeSlot> ordered = slots.lockOrdered();
        List<Long> remaining = ordered.stream().filter(s -> !s.isDisabled())
                .map(GoalHomeSlot::getGoalId).filter(value -> value != id).toList();
        assign(ordered, remaining);
    }
    private static void assign(List<GoalHomeSlot> ordered, List<Long> ids) {
        if (ordered.size() != 10) throw new IllegalStateException("主页配置槽位缺失");
        for (int i = 0; i < ordered.size(); i++) ordered.get(i).assign(i < ids.size() ? ids.get(i) : null);
    }
    public GoalHomeView configure(PermissionEvaluator.UserFact actor, long revision, List<Long> ids) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.GOAL_HOME_UPDATE, null, AuditSnapshot.empty());
        try {
            require(actor, PermissionOperation.edit);
            if (ids == null || ids.size() > 10 || new HashSet<>(ids).size() != ids.size()
                    || ids.stream().anyMatch(id -> id == null || id <= 0))
                throw BusinessException.invalid("goalIds", "须选择最多十个互不重复的有效目标");
            GoalHome home = lock(revision);
            for (long id : ids) {
                Goal goal = goals.lockActive(id).orElseThrow(BusinessException::notFound);
                if (goal.getState() != GoalState.IN_PROGRESS) throw BusinessException.conflict();
            }
            List<GoalHomeSlot> ordered = slots.lockOrdered();
            List<Long> previous = ordered.stream().filter(s -> s.getGoalId() != null)
                    .map(GoalHomeSlot::getGoalId).toList();
            AuditSnapshot before = homeSnapshot(previous);
            failure = failure.withBefore(before);
            assign(ordered, ids); home.advance();
            audit.record(actor.id(), AuditAction.GOAL_HOME_UPDATE, (Long) null,
                    before, homeSnapshot(ids));
            return homeView(home);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    private static AuditSnapshot homeSnapshot(List<Long> ids) {
        String joined = ids.stream().map(String::valueOf)
                .collect(java.util.stream.Collectors.joining(","));
        return AuditSnapshot.of("goalIds", joined).put("itemCount", ids.size());
    }
    public GoalHomeView home(PermissionEvaluator.UserFact actor) {
        require(actor, PermissionOperation.view);
        // 与归档/删除共享根锁，保证读到同一已提交配置版本和目标状态。
        GoalHome home = homes.lockRoot();
        if (home == null) throw new IllegalStateException("主页配置根缺失");
        return homeView(home);
    }
    private GoalHomeView homeView(GoalHome home) {
        // Permission checks may already have established an older RR snapshot.
        // Under the root lock, use current reads for both slots and their goals.
        List<GoalView> views = new ArrayList<>();
        for (GoalHomeSlot slot : slots.lockOrdered()) {
            if (!slot.isDisabled()) {
                Goal goal = goals.lockActive(slot.getGoalId()).orElseThrow(() -> new IllegalStateException("主页引用失效"));
                if (goal.getState() != GoalState.IN_PROGRESS) throw new IllegalStateException("主页引用已归档目标");
                views.add(view(goal));
            }
        }
        return new GoalHomeView(home.getRevision(), views);
    }
}
