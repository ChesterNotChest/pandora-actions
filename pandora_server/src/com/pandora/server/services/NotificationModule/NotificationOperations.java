package com.pandora.server.services.NotificationModule;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import static com.pandora.server.services.shared.ConditionalReadRevisions.Scope.NOTIFICATIONS;


import com.pandora.server.services.*;


import com.pandora.server.services.NotificationModule.NotificationDeliveryRules;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.requests.*;
import com.pandora.server.requests.NotificationDtos.*;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Component;
import org.springframework.transaction.IllegalTransactionStateException;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.beans.factory.annotation.Autowired;
import java.time.Instant;
import java.util.*;

/** Persistent in-app events. Task writers call this inside their existing task transaction/lock. */
@Component
public class NotificationOperations {
    private final NotificationRepository events;
    private final NotificationUserRepository inbox;
    private final TaskRepository tasks;
    private final TaskUserRepository associations;
    private final UserRepository users;
    private final UserFactsPort facts;
    private final TaskPermission permissions;
    private final BusinessTime clock;
    private final JournalRepository journals;
    private final TargetAccess targetAccess;
    private final CommentRepository comments;
    private final NotificationDeliveryRules rules;
    private final JournalAccess journalAccess;
    private final NotificationPushScheduler pushScheduler;
    private final CustomerLiaisonRepository liaisons;
    private final CustomerOperations customerAccess;
    @Autowired private ConditionalReadRevisions revisions;
    private void invalidateNotifications() {
        if (revisions != null) revisions.mark(NOTIFICATIONS);
    }
    /** 兼容既有单元测试的构造器；生产由下方完整构造器注入。 */
    public NotificationOperations(NotificationRepository events,NotificationUserRepository inbox,
            TaskRepository tasks,TaskUserRepository associations,UserRepository users,
            UserFactsPort facts,TaskPermission permissions,BusinessTime clock,
            JournalRepository journals,TargetAccess targetAccess,CommentRepository comments,
            NotificationDeliveryRules rules,JournalAccess journalAccess,
            NotificationPushScheduler pushScheduler) {
        this(events, inbox, tasks, associations, users, facts, permissions, clock, journals,
                targetAccess, comments, rules, journalAccess, pushScheduler, null, null);
    }

    @Autowired
    public NotificationOperations(NotificationRepository events,NotificationUserRepository inbox,
            TaskRepository tasks,TaskUserRepository associations,UserRepository users,
            UserFactsPort facts,TaskPermission permissions,BusinessTime clock,
            JournalRepository journals,TargetAccess targetAccess,CommentRepository comments,
            NotificationDeliveryRules rules,
            JournalAccess journalAccess,
            NotificationPushScheduler pushScheduler,
            CustomerLiaisonRepository liaisons,
            CustomerOperations customerAccess) {
        this.journals=journals;this.targetAccess=targetAccess;this.comments=comments;
        this.events=events;this.inbox=inbox;this.tasks=tasks;this.associations=associations;
        this.users=users;this.facts=facts;this.permissions=permissions;this.clock=clock;
        this.rules=rules;this.journalAccess=journalAccess;this.pushScheduler=pushScheduler;
        this.liaisons=liaisons;this.customerAccess=customerAccess;
    }
    private static void requireTransaction() {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalTransactionStateException("Notification publication requires an existing transaction");
        }
    }

    private String name(long id) {
        return users.findById(id).map(u -> u.getRealName()==null?u.getUsername():u.getRealName()).orElse("用户");
    }
    public Notification publishTaskEvent(Task task,NotificationEventType type,long actor,Long request) {
        requireTransaction();
        if(type==NotificationEventType.TASK_COMMENT_CREATED || type==NotificationEventType.JOURNAL_COMMENT_CREATED
                || type==NotificationEventType.TASK_ASSIGNED || type==NotificationEventType.TASK_CONTENT_UPDATED)
            throw new IllegalArgumentException("Viewing-only events require their dedicated business publication context");
        var existing=events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType("TASK",task.getId(),task.getNotificationRevision(),type);
        if(existing.isPresent()) {
            // 只有仍开放的请求允许幂等重放补齐当前审核人；结果事件重放不补建关系。
            Notification event=existing.get();
            if(type.request() && event.getResolutionState()==NotificationResolution.OPEN) {
                replayInsert(event, currentRecipients(task, type));
            }
            return event;
        }
        Instant at=clock.now();
        Notification event=events.save(new Notification(type,task,actor,name(actor),at,request));
        invalidateNotifications();
        List<NotificationUser> saved=currentRecipients(task, type).stream()
                .map(id -> new NotificationUser(event.getId(),id,at)).toList();
        inbox.saveAll(saved);
        // 只有新建事件登记系统推送；重放/关系刷新走上面的 existing 分支，不推送。
        pushScheduler.scheduleAfterCommit(event, recipientsOf(saved));
        return event;
    }

    private static List<Long> recipientsOf(List<NotificationUser> saved) {
        return saved.stream().map(NotificationUser::getUserId).distinct().toList();
    }
    /**
     * 按事件类型重算收件候选，统一消费 B 的权威事实：
     * 请求仅当前唯一审核人；结果/任务评论当前负责人 ∪ 有效关联人；日志评论日志创建人；
     * 评论再并入历史评论者。所有候选先经目标查看权，查看权不通过者不建立关系。
     */
    private Set<Long> currentRecipients(Task task,NotificationEventType type) {
        Set<Long> recipients=new LinkedHashSet<>();
        if(type.request()) {
            permissions.currentReviewer(task)
                    .filter(id -> canView(id,TargetType.TASK,task.getId()))
                    .ifPresent(recipients::add);
        } else {
            recipients.addAll(related(task));
            recipients.removeIf(id -> !canView(id,TargetType.TASK,task.getId()));
        }
        return recipients;
    }
    /** 重放补齐：已存在关系（含已个人删除）跳过；新行 deliveredAt=补齐时刻、readAt 为空。 */
    private void replayInsert(Notification event,Set<Long> candidates) {
        Instant at=clock.now();
        List<NotificationUser> missing=candidates.stream()
                .filter(id -> inbox.findByNotificationIdAndUserId(event.getId(),id).isEmpty())
                .map(id -> new NotificationUser(event.getId(),id,at)).toList();
        if(!missing.isEmpty()) { inbox.saveAll(missing); invalidateNotifications(); }
    }
    private boolean canView(long user, TargetType type, long target) {
        return facts.findFresh(user).map(actor -> targetAccess.canView(actor,type,target)).orElse(false);
    }

    /** 结果与评论的当前任务侧候选：当前负责人 ∪ 有效关联人，不再以历史创建人代理。 */
    private Set<Long> related(Task task) {
        Set<Long> ids=new LinkedHashSet<>();
        if(task.getResponsibleUserId()!=null) ids.add(task.getResponsibleUserId());
        associations.findByTaskIdAndDisabledFalseOrderByIdAsc(task.getId()).forEach(r -> ids.add(r.getUserId()));
        return ids;
    }
    private Notification informational(NotificationEventType type,TargetType targetType,long targetId,
            String targetName,long revision,long actor,Instant at,Long commentId,String summary,Set<Long> candidates) {
        var existing=events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(targetType.name(),targetId,revision,type);
        if(existing.isPresent()) {
            // 结果、评论与关联/内容变更的历史事件按发布时点关系保留；重放不得补建关系。
            return existing.get();
        }
        Notification event=events.save(new Notification(type,targetType.name(),targetId,targetName,revision,
                actor,name(actor),at,commentId,summary));
        invalidateNotifications();
        candidates.removeIf(id -> id==actor || !canView(id,targetType,targetId));
        List<NotificationUser> saved=candidates.stream().map(id -> new NotificationUser(event.getId(),id,at)).toList();
        inbox.saveAll(saved);
        // 只在新建事件时登记推送：已存在事件（历史/重放）不补推送、不改关系。
        pushScheduler.scheduleAfterCommit(event, recipientsOf(saved));
        return event;
    }
    /** Caller holds the existing target lock; commenting never changes task request metadata.
     *  去重与重放补齐由 {@link #informational} 统一处理，重放沿用作者排除与查看权过滤。 */
    public void commentCreated(Comment comment) {
        requireTransaction();
        TargetType type=comment.getTargetType(); long id=comment.getTargetId();
        NotificationEventType event=type==TargetType.TASK?NotificationEventType.TASK_COMMENT_CREATED:NotificationEventType.JOURNAL_COMMENT_CREATED;
        Set<Long> candidates=comments.participantIds(type,id);
        String targetName;
        if(type==TargetType.TASK) {
            Task task=tasks.findById(id).orElseThrow(ApiException::taskNotFound);
            candidates.addAll(related(task)); targetName=task.getName();
        } else {
            Journal journal=journals.find(id).orElseThrow(BusinessException::notFound);
            candidates.add(journal.getCreatorId()); targetName=name(journal.getCreatorId())+" "+journal.getDate()+" 日志";
        }
        String body=comment.getComment();
        int length=body.codePointCount(0,body.length());
        String snippet=body.substring(0,body.offsetByCodePoints(0,Math.min(length,160)))+(length>160?"…":"");
        informational(event,type,id,targetName,comment.getId(),comment.getCreatorId(),comment.getCreatedAt(),comment.getId(),
                name(comment.getCreatorId())+"："+snippet,candidates);
    }
    public void assigned(long taskId,long actor,Collection<Long> added) {
        requireTransaction();
        if(added==null || added.isEmpty()) return;
        Task task=tasks.findById(taskId).orElseThrow(ApiException::taskNotFound);
        task.nextNotificationRevision();tasks.save(task);
        informational(NotificationEventType.TASK_ASSIGNED,TargetType.TASK,taskId,task.getName(),task.getNotificationRevision(),
                actor,clock.now(),null,name(actor)+"将你加入了任务「"+task.getName()+"」",new LinkedHashSet<>(added));
    }
    /** Exempt transitions publish the same result as a human approval, without a request. */
    public Notification approveImmediately(long taskId,long actor) {
        requireTransaction();
        return approveImmediately(taskId, actor, NotificationEventType.TASK_REVIEW_APPROVED);
    }
    /** 免审验收不创建待处理申请，直接发布自动完成结果。 */
    public Notification completeImmediately(long taskId, long actor) {
        requireTransaction();
        return approveImmediately(taskId, actor, NotificationEventType.TASK_CLOSED);
    }
    private Notification approveImmediately(long taskId, long actor, NotificationEventType type) {
        invalidateNotifications();
        Task task=tasks.findById(taskId).orElseThrow(ApiException::taskNotFound);
        Long active=task.getActiveRequestNotificationId();
        if(active!=null) events.findById(active).ifPresent(n -> n.resolve(
                NotificationResolution.SUPERSEDED,null,null,clock.now(),"已由即时审核通过替代"));
        task.setActiveRequestNotificationId(null);
        task.nextNotificationRevision();tasks.save(task);
        Notification result=publishTaskEvent(task,type,actor,null);
        result.markAutomaticApproval();
        return result;
    }
    public void request(long taskId,long actor,boolean closing) {
        requireTransaction();
        invalidateNotifications();
        Task task=tasks.findById(taskId).orElseThrow(ApiException::taskNotFound);
        if(task.getActiveRequestNotificationId()!=null) events.findById(task.getActiveRequestNotificationId()).ifPresent(n ->
                n.resolve(NotificationResolution.SUPERSEDED,null,null,clock.now(),"已由新的申请替代"));
        task.nextNotificationRevision();
        Notification event=publishTaskEvent(task,closing?NotificationEventType.TASK_CLOSE_REQUESTED:NotificationEventType.TASK_REVIEW_REQUESTED,actor,null);
        task.setActiveRequestNotificationId(event.getId());
        tasks.save(task);
    }
    /** 交接请求与内容审核请求拥有独立的身份和结案流程。 */
    public Notification requestHandover(Task task, long actor, long handoverRequestId, long targetUserId) {
        requireTransaction();
        var existing = events.findByHandoverRequestId(handoverRequestId);
        if (existing.isPresent()) {
            Notification event = existing.get();
            if (event.getResolutionState() == NotificationResolution.OPEN) replayInsert(event, currentRecipients(task, NotificationEventType.TASK_HANDOVER_REQUESTED));
            return event;
        }
        Instant at = clock.now();
        Notification event = events.save(Notification.handover(task, actor, name(actor), name(targetUserId), at, handoverRequestId));
        invalidateNotifications();
        List<NotificationUser> saved = currentRecipients(task, NotificationEventType.TASK_HANDOVER_REQUESTED).stream()
                .map(id -> new NotificationUser(event.getId(), id, at)).toList();
        inbox.saveAll(saved);
        // 只有新建交接请求事件推送；接受/驳回只更新原事件（resolveHandover），不推送。
        pushScheduler.scheduleAfterCommit(event, recipientsOf(saved));
        return event;
    }
    /** 当前业务时刻；客户对接服务复用同一时钟。 */
    public Instant now() {
        return clock.now();
    }

    /**
     * 员工新增待审对接记录：向全部当前在职且 cust edit=mng 的创始人发布一条请求，
     * 事务提交后由通用调度逐人推送。创始人免审查不调用本方法。
     */
    public void customerLiaisonRequested(Liaison liaison, long actor) {
        requireTransaction();
        String actorName=name(actor);
        Instant at=clock.now();
        String targetName="客户对接记录";
        Notification event=events.save(Notification.customerLiaisonRequest(liaison.getId(),
                targetName, actor, actorName, at, actorName+"提交了客户对接记录，等待审核"));
        invalidateNotifications();
        List<NotificationUser> saved=new ArrayList<>();
        if (customerAccess != null) {
            for (Long founder : facts.idsWithRoles(EnumSet.of(Role.FOUNDER))) {
                boolean eligible=facts.findFresh(founder)
                        .filter(customerAccess::canManage).isPresent();
                if (eligible) saved.add(new NotificationUser(event.getId(), founder, at));
            }
        }
        inbox.saveAll(saved);
        pushScheduler.scheduleAfterCommit(event, recipientsOf(saved));
    }

    /**
     * 创始人显式审核：结案原请求并向仍看权的作者发布一条结果事件。
     * 请求结案本身不额外登记推送，只有新结果事件走 after-commit。
     */
    public Notification customerLiaisonReviewed(Liaison liaison, long actor, boolean accepted,
                                                 String reviewComment) {
        requireTransaction();
        Notification request=events.findByTargetTypeAndTargetIdAndTaskRevisionAndEventType(
                "CUSTOMER_LIAISON", liaison.getId(), 0L,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED)
                .orElseThrow(() -> ApiException.stateConflict("客户对接请求通知已失效"));
        Instant at=clock.now();
        String actorName=name(actor);
        String reason=accepted?"同意":"驳回";
        request.resolve(accepted?NotificationResolution.APPROVED:NotificationResolution.REJECTED,
                actor, actorName, at, reason);
        NotificationEventType type=accepted?NotificationEventType.CUSTOMER_LIAISON_APPROVED
                :NotificationEventType.CUSTOMER_LIAISON_REJECTED;
        String summary=actorName+(accepted?"通过了":"驳回了")+"客户对接记录"
                +(reviewComment==null?"":"："+reviewComment);
        Notification result=events.save(Notification.customerLiaisonResult(type, liaison.getId(),
                "客户对接记录", actor, actorName, at, request.getId(), summary));
        result.recordProcessor(actor, actorName, at, reason);
        invalidateNotifications();
        List<NotificationUser> saved=new ArrayList<>();
        if (customerAccess != null) {
            boolean authorCanView=facts.findFresh(liaison.getAuthorUserId())
                    .filter(a -> customerAccess.canView(a, liaison.getCustomerId())).isPresent();
            if (authorCanView) {
                saved.add(new NotificationUser(result.getId(), liaison.getAuthorUserId(), at));
            }
        }
        inbox.saveAll(saved);
        pushScheduler.scheduleAfterCommit(result, recipientsOf(saved));
        return result;
    }

    public void resolveHandover(long notificationId, long handoverRequestId, long actor, boolean accepted) {
        requireTransaction();
        Notification event = events.findById(notificationId).orElseThrow(() -> ApiException.stateConflict("交接通知已失效"));
        if (event.getEventType() != NotificationEventType.TASK_HANDOVER_REQUESTED
                || !Objects.equals(event.getHandoverRequestId(), handoverRequestId))
            throw ApiException.stateConflict("通知不属于此交接申请");
        event.resolve(accepted ? NotificationResolution.APPROVED : NotificationResolution.REJECTED,
                actor, name(actor), clock.now(), accepted ? "同意" : "驳回");
        invalidateNotifications();
    }
    public void requireHandoverSource(long taskId, long handoverRequestId, Long notificationId, boolean requireOpen) {
        if (notificationId == null) return;
        Notification event = events.findById(notificationId).orElseThrow(() -> ApiException.stateConflict("交接通知已失效"));
        if (event.getTargetId() != taskId || event.getEventType() != NotificationEventType.TASK_HANDOVER_REQUESTED
                || !Objects.equals(event.getHandoverRequestId(), handoverRequestId)
                || (requireOpen && event.getResolutionState() != NotificationResolution.OPEN))
            throw ApiException.stateConflict("通知不属于当前交接申请");
    }
    public void resolveHandover(long handoverRequestId, long actor, boolean accepted) {
        requireTransaction();
        events.findByHandoverRequestId(handoverRequestId).ifPresent(event ->
                resolveHandover(event.getId(), handoverRequestId, actor, accepted));
    }
    public void requireCurrentRequest(Task task,Long requestId) {
        if(requestId==null) return;
        if(!requestId.equals(task.getActiveRequestNotificationId())) throw ApiException.stateConflict("该通知对应的申请已失效，请刷新查看");
        Notification event=events.findById(requestId).orElseThrow(() -> ApiException.stateConflict("申请已失效"));
        boolean closing=task.getStatus()==TaskStatus.TO_BE_CLOSED;
        if(event.getTargetId()!=task.getId() || event.getResolutionState()!=NotificationResolution.OPEN
                || event.getEventType()!=(closing?NotificationEventType.TASK_CLOSE_REQUESTED:NotificationEventType.TASK_REVIEW_REQUESTED))
            throw ApiException.stateConflict("申请已被处理或不是当前轮次");
    }
    public void resolve(long taskId,long actor,boolean closing,ReviewDecision decision) {
        requireTransaction();
        invalidateNotifications();
        Task task=tasks.findById(taskId).orElseThrow(ApiException::taskNotFound);
        Long request=task.getActiveRequestNotificationId();
        Instant at=clock.now();
        String actorName=name(actor);
        String reason=decision==ReviewDecision.ACCEPT?"同意":"驳回";
        if(request!=null) events.findById(request).ifPresent(n -> n.resolve(
                decision==ReviewDecision.ACCEPT?NotificationResolution.APPROVED:NotificationResolution.REJECTED,
                actor,actorName,at,reason));
        task.nextNotificationRevision();tasks.save(task);
        Notification result=publishTaskEvent(task,closing?(decision==ReviewDecision.ACCEPT?NotificationEventType.TASK_CLOSED:NotificationEventType.TASK_CLOSE_REJECTED)
                :(decision==ReviewDecision.ACCEPT?NotificationEventType.TASK_REVIEW_APPROVED:NotificationEventType.TASK_REVIEW_REJECTED),actor,request);
        result.recordProcessor(actor,actorName,at,reason);
    }
    public PageResult<Summary> page(long user,int page,int size) {
        return page(user,page,size,InboxFilter.ALL,EventCategory.ALL);
    }
    /**
     * 统一资格读取：本人未删除关系、目标当前查看权、事件候选与待处理状态全部
     * 下沉为同一条数据库谓词，由数据库完成过滤、total、排序和分页。
     *
     * <p>任务查看范围复用 {@link TaskPermission#viewScope} 的权威组织事实参数；
     * 请求候选的任务由 B 的当前唯一审核人解析器在服务层圈定后传入，SQL 不复制
     * 审核树。日志范围复用 {@link JournalAccess}。筛选只收窄本人关系集合，不扩大
     * 收件人范围，也不在取页结果上二次过滤导致 total 与列表错位。
     */
    public PageResult<Summary> page(long user,int page,int size,InboxFilter filter,EventCategory category) {
        Paging.requireValid(page,size);
        NotificationDeliveryRules.ReadBatch batch=rules.beginRead(user);
        Optional<PermissionEvaluator.UserFact> actor=batch.actor();
        if(actor.isEmpty()) return new PageResult<>(List.of(),page,size,0,true);
        boolean custEditMng=batch.canManageCustomers();
        EnumSet<NotificationEventType> types=switch(category) {
            case ALL -> EnumSet.allOf(NotificationEventType.class);
            case REVIEW -> EnumSet.of(NotificationEventType.TASK_REVIEW_REQUESTED,NotificationEventType.TASK_CLOSE_REQUESTED,NotificationEventType.TASK_HANDOVER_REQUESTED,
                    NotificationEventType.TASK_REVIEW_APPROVED,NotificationEventType.TASK_REVIEW_REJECTED,
                    NotificationEventType.TASK_CLOSED,NotificationEventType.TASK_CLOSE_REJECTED,
                    NotificationEventType.CUSTOMER_LIAISON_REQUESTED,
                    NotificationEventType.CUSTOMER_LIAISON_APPROVED,
                    NotificationEventType.CUSTOMER_LIAISON_REJECTED);
            case COMMENT -> EnumSet.of(NotificationEventType.TASK_COMMENT_CREATED,NotificationEventType.JOURNAL_COMMENT_CREATED);
            case UPDATE -> EnumSet.of(NotificationEventType.TASK_ASSIGNED,NotificationEventType.TASK_CONTENT_UPDATED);
        };
        boolean review=category==EventCategory.ALL || category==EventCategory.REVIEW;
        boolean comment=category==EventCategory.ALL || category==EventCategory.COMMENT;
        boolean update=category==EventCategory.ALL || category==EventCategory.UPDATE;
        List<NotificationEventType> requestTypes=List.of(NotificationEventType.TASK_REVIEW_REQUESTED,
                NotificationEventType.TASK_CLOSE_REQUESTED,NotificationEventType.TASK_HANDOVER_REQUESTED,
                NotificationEventType.CUSTOMER_LIAISON_REQUESTED);
        List<NotificationEventType> resultTypes=List.of(NotificationEventType.TASK_REVIEW_APPROVED,
                NotificationEventType.TASK_REVIEW_REJECTED,NotificationEventType.TASK_CLOSED,
                NotificationEventType.TASK_CLOSE_REJECTED,
                NotificationEventType.CUSTOMER_LIAISON_APPROVED,
                NotificationEventType.CUSTOMER_LIAISON_REJECTED);
        List<NotificationEventType> taskCommentTypes=List.of(NotificationEventType.TASK_COMMENT_CREATED);
        List<NotificationEventType> updateTypes=List.of(NotificationEventType.TASK_ASSIGNED,
                NotificationEventType.TASK_CONTENT_UPDATED);
        List<NotificationEventType> journalCommentTypes=List.of(NotificationEventType.JOURNAL_COMMENT_CREATED);

        var view=batch.taskViewScope();
        Set<Long> reviewTaskIds=new LinkedHashSet<>();
        if(review) {
            List<Long> requestTaskIds=events.requestTargetIdsForUser(user,requestTypes);
            if(!requestTaskIds.isEmpty()) {
                batch.prepareTargets(TargetType.TASK,requestTaskIds);
                for(Long taskId:requestTaskIds) {
                    if(batch.currentReviewer(taskId)
                            .filter(reviewer->reviewer==user).isPresent()) {
                        reviewTaskIds.add(taskId);
                    }
                }
            }
        }
        boolean journalComment=comment;
        boolean journalAll=false;
        List<Long> journalVisible=List.of();
        if(journalComment) {
            try {
                JournalRepository.Scope journalScope=journalAccess.scope(actor.get());
                journalAll=journalScope.all();
                journalVisible=List.copyOf(journalScope.visibleCreatorIds());
            } catch(BusinessException noJournalView) {
                journalComment=false;
            }
        }
        var query=new NotificationRepository.InboxQuery(user,filter==InboxFilter.UNREAD,
                filter==InboxFilter.PENDING,types,
                review,review,comment,update,journalComment,
                requestTypes,resultTypes,taskCommentTypes,updateTypes,journalCommentTypes,
                !reviewTaskIds.isEmpty(),reviewTaskIds,journalAll,journalVisible,
                view.kind()==TaskPermission.TaskViewScope.Kind.ALL,
                view.kind()==TaskPermission.TaskViewScope.Kind.DEPARTMENT,
                view.kind()==TaskPermission.TaskViewScope.Kind.TEAM,
                view.kind()==TaskPermission.TaskViewScope.Kind.OWNER,
                view.kind()==TaskPermission.TaskViewScope.Kind.SELF_ANY,
                view.departmentId()==null?-1:view.departmentId(),
                view.teamMemberIds().isEmpty()?List.of(-1L):view.teamMemberIds(),
                customerAccess != null && batch.viewAllCustomers(),
                custEditMng,
                clock.now(),user);
        long total=events.countInbox(query);
        // 合法大页码也必须用长整型计算窗口；超出总数时不发起取页，避免 int 偏移溢出。
        long offset=(long)page*size;
        if(com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(),page,size,total,true);
        }
        List<Summary> summaries=new ArrayList<>();
        if(offset<total && offset<=Integer.MAX_VALUE) {
            List<Object[]> rows=events.pageInbox(query,org.springframework.data.domain.PageRequest.of(page,size));
            List<Notification> pageNotifications=new ArrayList<>();
            for(Object[] row:rows) pageNotifications.add((Notification)row[0]);
            batch.prepareRender(pageNotifications);
            for(Object[] row:rows) {
                Notification n=(Notification)row[0];
                Detail v=render(n,(Instant)row[1],user,batch);
                summaries.add(new Summary(v.id(),v.eventType(),v.title(),v.summary(),v.occurredAt(),
                        v.readAt(),v.resolutionState(),v.targetAvailability()));
            }
        }
        // total 与 last 同源于数据库过滤谓词：恰好填满整页且无更多条目时 last=true。
        return new PageResult<>(summaries,page,size,total,offset+size>=total);
    }
    public Detail detail(long user,long id) {
        Notification n=events.findById(id).orElseThrow(ApiException::taskNotFound);
        NotificationUser r=relation(id,user);
        NotificationDeliveryRules.ReadBatch batch=rules.beginRead(user);
        if(!batch.deliverable(n)) throw ApiException.forbidden();
        batch.prepareRender(List.of(n));
        return render(n,r.getReadAt(),user,batch);
    }
    private NotificationUser relation(long id,long user) {
        return inbox.findByNotificationIdAndUserId(id,user)
                .filter(r -> r.getDeletedAt()==null).orElseThrow(ApiException::forbidden);
    }
    /** 未读=本人未删除关系 ∧ 当前收件资格成立；已处理但仍有资格者继续计入。 */
    public Unread unread(long user) {
        return unread(user,rules.beginRead(user));
    }
    private Unread unread(long user,NotificationDeliveryRules.ReadBatch batch) {
        int count=0;
        List<Notification> rows=new ArrayList<>();
        for(Object[] row:events.inboxRowsForUser(user,true,EnumSet.allOf(NotificationEventType.class))) {
            rows.add((Notification)row[0]);
        }
        batch.prepare(rows);
        for(Notification n:rows) {
            if(batch.deliverable(n)) count++;
        }
        return new Unread(count);
    }
    public Read read(long user,long id) {
        if(!events.existsById(id)) throw ApiException.taskNotFound();
        relation(id,user);
        NotificationDeliveryRules.ReadBatch batch=rules.beginRead(user);
        requireEligible(user,id,batch);
        // markRead is the atomic first-write-only repository operation. READ_COMMITTED
        // lets a losing update observe the winner's time and current unread count,
        // instead of the pre-update snapshot established by the membership check.
        if (inbox.markRead(id,user,clock.now()) > 0) invalidateNotifications();
        return new Read(relation(id,user).getReadAt(),unread(user,batch).unreadCount());
    }

    public Read markUnread(long user,long id) {
        if(!events.existsById(id)) throw ApiException.taskNotFound();
        relation(id,user);
        NotificationDeliveryRules.ReadBatch batch=rules.beginRead(user);
        requireEligible(user,id,batch);
        if (inbox.markUnread(id,user) > 0) invalidateNotifications();
        return new Read(relation(id,user).getReadAt(),unread(user,batch).unreadCount());
    }
    /** 标读资格与列表、详情同一谓词：资格不符者拒绝，不写读态。 */
    private void requireEligible(long user,long id,NotificationDeliveryRules.ReadBatch batch) {
        Notification n=events.findById(id).orElseThrow(ApiException::taskNotFound);
        if(!batch.deliverable(n)) throw ApiException.forbidden();
    }
    public Unread delete(long user,long id) {
        if(!events.existsById(id)) throw ApiException.taskNotFound();
        // 个人删除幂等：关系存在时写入本人 deletedAt；关系不存在（含此前已删除）
        // 成功无操作——不报错、不建关系、不改通知事件或其他收件人关系。
        if(inbox.findByNotificationIdAndUserId(id,user).isPresent()) {
            if (inbox.hide(id,user,clock.now()) > 0) invalidateNotifications();
        }
        return unread(user);
    }

    /**
     * 资格不符的收件人在 page/detail 入口已被拒绝，这里不再处理失权脱敏回退：
     * availability 仅 AVAILABLE/UNAVAILABLE；canProcess 由 current 全组条件
     * （请求开放 ∧ 当前轮次指针 ∧ 事件类型与任务状态匹配）加当前唯一审核人独立决定，
     * 与读取授权分离。
     */
    private Detail render(Notification n,Instant readAt,long user,NotificationDeliveryRules.ReadBatch batch) {
        TargetType targetType=TargetType.valueOf(n.getTargetType());
        Task task=targetType==TargetType.TASK?batch.task(n.getTargetId()):null;
        Liaison liaison=null;
        Long customerId=null;
        boolean exists;
        if (targetType==TargetType.CUSTOMER_LIAISON) {
            liaison=batch.liaison(n.getTargetId());
            if (liaison != null) {
                customerId=liaison.getCustomerId();
                exists=batch.targetVisible(TargetType.CUSTOMER_LIAISON,n.getTargetId());
            } else {
                exists=false;
            }
        } else {
            exists=targetType==TargetType.TASK?task!=null:batch.activeJournal(n.getTargetId()).isPresent();
        }
        if(exists && n.getCommentId()!=null) {
            exists=batch.commentAvailable(targetType,n.getTargetId(),n.getCommentId());
        }
        String availability=exists?"AVAILABLE":"UNAVAILABLE";
        String masked=!exists?"相关内容已不可用":null;
        Notification handling=batch.handling(n);
        boolean current=false;
        if (exists && targetType==TargetType.CUSTOMER_LIAISON && liaison != null) {
            current = n.getEventType()==NotificationEventType.CUSTOMER_LIAISON_REQUESTED
                    && n.getResolutionState()==NotificationResolution.OPEN
                    && liaison.getStatus()==LiaisonStatus.PENDING;
        } else if (exists && task!=null) {
            current = n.getEventType().request() && n.getResolutionState()==NotificationResolution.OPEN
                && Objects.equals(task.getActiveRequestNotificationId(),n.getId())
                && ((n.getEventType()==NotificationEventType.TASK_CLOSE_REQUESTED && task.getStatus()==TaskStatus.TO_BE_CLOSED)
                    || (n.getEventType()==NotificationEventType.TASK_REVIEW_REQUESTED && task.getStatus()==TaskStatus.PENDING_REVIEW));
            if (n.getEventType() == NotificationEventType.TASK_HANDOVER_REQUESTED) {
                current = batch.currentReviewer(task).isPresent()
                        && batch.currentHandover(n,task);
            }
        }
        boolean process;
        if (targetType==TargetType.CUSTOMER_LIAISON) {
            process=current && batch.canManageCustomers();
        } else {
            process=current && task!=null
                    && batch.currentReviewer(task).filter(reviewer -> reviewer == user).isPresent();
        }
        // 处理事实只来自共享请求记录上的真实快照；历史缺失保持缺失，
        // 不以通知作者或发生时间猜测、补造处理人/时间/结果。
        return new Detail(n.getId(),n.getEventType(),exists?n.getTitle():masked,exists?displayBody(n):masked,
                n.getOccurredAt(),readAt,n.getResolutionState(),availability,
                exists?n.getTargetType():null,exists?n.getTargetId():null,exists?n.getTargetNameSnapshot():null,
                exists?handling.getProcessedBy():null,
                exists?handling.getProcessorNameSnapshot():null,
                exists?handling.getProcessedAt():null,
                exists?handling.getResolutionReason():null,exists,process,
                exists&&n.getEventType().request()?n.getId():null,exists?n.getCommentId():null,
                exists?customerId:null);
    }
    /** 系统通知与应用内详情共用同一正文：结果事件用统一文案，其余用事件摘要。 */
    public static String displayBody(Notification n) {
        String unified=n.getEventType().resultBody(n.getTargetNameSnapshot());
        return unified!=null?unified:n.getBodySummary();
    }
}
