package com.pandora.server.schema;

import java.util.Collections;
import java.util.EnumSet;
import java.util.Set;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;

/**
 * 系统日志的固定动作码。
 *
 * <p>动作码按现有业务写接口固定，不从 HTTP 方法、路径、请求体或类名推导。
 * 每个动作同时声明允许的目标类型与关联类型，{@code AdminAuditRecorder} 在写入前
 * 据此校验，避免调用方用同一个动作码写入任意目标或自由文本。
 *
 * <p>枚举名即落库值与 API 值；重命名属于破坏性契约变更。
 */
public enum AuditAction {

    PROFILE_UPDATE(AuditTargetType.USER, false),
    OWN_PASSWORD_CHANGE(AuditTargetType.USER, false),

    USER_CREATE(AuditTargetType.USER, false),
    USER_UPDATE(AuditTargetType.USER, false),
    USER_DISABLE(AuditTargetType.USER, false),
    USER_RESTORE(AuditTargetType.USER, false),
    LEGACY_AFFILIATION_EXPORT(AuditTargetType.DEPARTMENT, AuditTargetType.TEAM, AuditRelatedType.USER),
    USER_PASSWORD_RESET(AuditTargetType.USER, false),

    DEPARTMENT_CREATE(AuditTargetType.DEPARTMENT, false),
    DEPARTMENT_UPDATE(AuditTargetType.DEPARTMENT, false),
    DEPARTMENT_DISABLE(AuditTargetType.DEPARTMENT, false),
    DEPARTMENT_MEMBER_ADD(AuditTargetType.DEPARTMENT, true, AuditRelatedType.USER),
    DEPARTMENT_MEMBER_REMOVE(AuditTargetType.DEPARTMENT, true, AuditRelatedType.USER),

    TEAM_CREATE(AuditTargetType.TEAM, false),
    TEAM_UPDATE(AuditTargetType.TEAM, false),
    TEAM_DISABLE(AuditTargetType.TEAM, false),
    TEAM_MEMBER_ADD(AuditTargetType.TEAM, true, AuditRelatedType.USER),
    TEAM_MEMBER_REMOVE(AuditTargetType.TEAM, true, AuditRelatedType.USER),

    GOAL_CREATE(AuditTargetType.GOAL, false),
    GOAL_UPDATE(AuditTargetType.GOAL, false),
    GOAL_ARCHIVE(AuditTargetType.GOAL, false),
    GOAL_DISABLE(AuditTargetType.GOAL, false),
    GOAL_HOME_UPDATE(AuditTargetType.GOAL_HOME, false),

    CUSTOMER_CREATE(AuditTargetType.CUSTOMER, false),
    CUSTOMER_IMPORT(AuditTargetType.CUSTOMER, false),
    CUSTOMER_UPDATE(AuditTargetType.CUSTOMER, false),
    CUSTOMER_LIAISON_CREATE(AuditTargetType.CUSTOMER, false),
    CUSTOMER_LIAISON_REVIEW(AuditTargetType.CUSTOMER, false),
    MEMBERSHIP_CREATE(AuditTargetType.MEMBERSHIP, false),
    MEMBERSHIP_UPDATE(AuditTargetType.MEMBERSHIP, false),
    CUSTOMER_MEMBERSHIP_ADD(AuditTargetType.CUSTOMER, true),
    CUSTOMER_MEMBERSHIP_REMOVE(AuditTargetType.CUSTOMER, true),
    CUSTOMER_USER_SET(AuditTargetType.CUSTOMER_USER, false, AuditRelatedType.USER),
    CUSTOMER_USER_REMOVE(AuditTargetType.CUSTOMER_USER, false, AuditRelatedType.USER),
    /** 任务—客户关系：目标为客户，关联为任务；同一动作码覆盖创建、幂等重放与重绑。 */
    CUSTOMER_TASK_BIND(AuditTargetType.CUSTOMER, false, AuditRelatedType.TASK),
    CUSTOMER_TASK_UNBIND(AuditTargetType.CUSTOMER, false, AuditRelatedType.TASK),

    EMPLOYEE_CONTRACT_CREATE(AuditTargetType.EMPLOYEE_CONTRACT, false),
    EMPLOYEE_CONTRACT_DISABLE(AuditTargetType.EMPLOYEE_CONTRACT, false),
    EMPLOYEE_CONTRACT_UPLOAD(AuditTargetType.USER, false),

    TASK_CREATE(AuditTargetType.TASK, false),
    TASK_UPDATE(AuditTargetType.TASK, false),
    TASK_RESPONSIBLE_SUCCESSION(AuditTargetType.TASK, false),
    TASK_HANDOVER_REQUEST(AuditTargetType.TASK, false),
    TASK_HANDOVER_REVIEW(AuditTargetType.TASK, false),
    TASK_REVIEW(AuditTargetType.TASK, false),
    TASK_RESUBMIT(AuditTargetType.TASK, false),
    TASK_TERMINATE(AuditTargetType.TASK, false),
    TASK_ASSIGNEES_REPLACE(AuditTargetType.TASK, false),
    TASK_RESTORE(AuditTargetType.TASK, false),
    PERSONAL_TOP_TASKS_UPDATE(AuditTargetType.USER, false),

    JOURNAL_CREATE(AuditTargetType.JOURNAL, false),
    JOURNAL_UPDATE(AuditTargetType.JOURNAL, false),
    JOURNAL_BACKFILL(AuditTargetType.JOURNAL, false),

    TAG_CREATE(AuditTargetType.TAG, false),
    TAG_UPDATE(AuditTargetType.TAG, false),
    TAG_DISABLE(AuditTargetType.TAG, false),
    TAG_TARGET_ADD(AuditTargetType.TASK, AuditTargetType.JOURNAL, AuditRelatedType.TAG),
    TAG_TARGET_REMOVE(AuditTargetType.TASK, AuditTargetType.JOURNAL, AuditRelatedType.TAG),

    COMMENT_CREATE(AuditTargetType.COMMENT, true, AuditRelatedType.TASK, AuditRelatedType.JOURNAL),
    COMMENT_DELETE(AuditTargetType.COMMENT, true, AuditRelatedType.TASK, AuditRelatedType.JOURNAL);

    private final Set<AuditTargetType> targetTypes;
    private final Set<AuditRelatedType> relatedTypes;
    private final boolean targetRequired;

    AuditAction(AuditTargetType targetType, boolean targetRequired) {
        this(EnumSet.of(targetType), EnumSet.noneOf(AuditRelatedType.class), targetRequired);
    }

    AuditAction(AuditTargetType targetType, boolean targetRequired, AuditRelatedType relatedType) {
        this(EnumSet.of(targetType), EnumSet.of(relatedType), targetRequired);
    }

    AuditAction(AuditTargetType first, AuditTargetType second, AuditRelatedType relatedType) {
        this(EnumSet.of(first, second), EnumSet.of(relatedType), true);
    }

    AuditAction(AuditTargetType targetType, boolean targetRequired,
                AuditRelatedType firstRelated, AuditRelatedType secondRelated) {
        this(EnumSet.of(targetType), EnumSet.of(firstRelated, secondRelated), targetRequired);
    }

    AuditAction(Set<AuditTargetType> targetTypes, Set<AuditRelatedType> relatedTypes, boolean targetRequired) {
        this.targetTypes = Collections.unmodifiableSet(EnumSet.copyOf(targetTypes));
        this.relatedTypes = relatedTypes.isEmpty()
                ? Set.of()
                : Collections.unmodifiableSet(EnumSet.copyOf(relatedTypes));
        this.targetRequired = targetRequired;
    }

    /** 该动作允许的目标类型；调用方仍需传入真实目标。 */
    public Set<AuditTargetType> targetTypes() {
        return targetTypes;
    }

    /** 该动作要求的关联类型；空集合表示不得携带关联。 */
    public Set<AuditRelatedType> relatedTypes() {
        return relatedTypes;
    }

    /** 是否存在目标标识；只有 {@link #GOAL_HOME_UPDATE} 允许为空。 */
    public boolean targetRequired() {
        return targetRequired;
    }

    /**
     * 单一目标动作的默认目标类型。
     *
     * <p>动态目标动作（标签关系、评论）必须由调用方显式给出目标类型。
     */
    public AuditTargetType defaultTargetType() {
        if (targetTypes.size() != 1) {
            throw new IllegalStateException("动作 " + name() + " 的目标类型必须由调用方显式给出");
        }
        return targetTypes.iterator().next();
    }
}
