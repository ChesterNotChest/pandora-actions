package com.pandora.server.services;

import com.pandora.server.requests.AuditDetail;
import com.pandora.server.schema.AuditAction;

import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.Set;

/**
 * 审计详情的逐动作正向白名单。
 *
 * <p>这是 design D9.2 的集中落地：动作声明“可以保存哪些键”，而不是先接受任意
 * 安全键再由黑名单挑出敏感键。目标/关联类型是每个动作都保留的安全最小基线；
 * 具体 id 已在表的目标/关联列中，不重复塞进详情。
 *
 * <p>成功路径遇到未声明键直接抛错，让业务事务回滚，避免未知键静默落表；失败路径
 * 不能覆盖原错误，因此只保留白名单条目并标记 truncated，保留安全的最小记录。
 * 动作的正常有用字段（如 title/status/dueDate/assigneeCount/name/color）必须出现在
 * 对应白名单中，不能因为收紧而把所有详情变成空壳。
 */
public final class AuditDetailPolicy {

    private static final Set<String> BASELINE = Set.of("targetType", "relatedType");

    private AuditDetailPolicy() {
    }

    /** 返回动作允许的详情键集合，总是包含目标/关联类型基线。 */
    public static Set<String> allowedKeys(AuditAction action) {
        if (action == null) {
            return BASELINE;
        }
        return switch (action) {
            case PROFILE_UPDATE, USER_UPDATE ->
                    keys("changedFields", "username", "credentialReset");
            case USER_CREATE -> keys("username", "credentialReset");
            case USER_DISABLE -> keys("changedFields");
            case OWN_PASSWORD_CHANGE, USER_PASSWORD_RESET -> keys("credentialReset");

            case DEPARTMENT_CREATE, DEPARTMENT_UPDATE, DEPARTMENT_DISABLE,
                 DEPARTMENT_MEMBER_ADD, DEPARTMENT_MEMBER_REMOVE ->
                    keys("name", "status", "memberRole");
            case TEAM_CREATE, TEAM_UPDATE, TEAM_DISABLE,
                 TEAM_MEMBER_ADD, TEAM_MEMBER_REMOVE ->
                    keys("name", "status", "memberRole");

            case GOAL_CREATE, GOAL_UPDATE, GOAL_ARCHIVE, GOAL_DISABLE ->
                    keys("title", "status");
            case GOAL_HOME_UPDATE -> keys("sectionKeys", "itemCount");

            case TASK_CREATE ->
                    keys("title", "status", "dueDate", "assigneeCount", "initialTagCount");
            case TASK_UPDATE, TASK_DISABLE, TASK_REVIEW,
                 TASK_RESUBMIT, TASK_TERMINATE, TASK_ASSIGNEES_REPLACE ->
                    keys("title", "status", "dueDate", "assigneeCount",
                            "addedCount", "removedCount");
            case PERSONAL_TOP_TASKS_UPDATE -> keys("taskCount", "changedOrder");

            case JOURNAL_CREATE, JOURNAL_UPDATE, JOURNAL_BACKFILL ->
                    keys("businessDate", "contentSummary", "referenceCount", "initialTagCount");

            case TAG_CREATE, TAG_UPDATE, TAG_DISABLE -> keys("name", "color", "status");
            case TAG_TARGET_ADD, TAG_TARGET_REMOVE -> keys("tagName");

            case COMMENT_CREATE, COMMENT_DELETE -> keys("contentSummary", "commentId");
        };
    }

    /**
     * 按动作校验/收紧详情。
     *
     * @param action  固定动作码
     * @param details 已经补过目标/关联基线的详情
     * @param success 成功路径未知键抛错；失败路径只保留白名单并标记截断
     */
    public static AuditDetails enforce(AuditAction action, AuditDetails details, boolean success) {
        AuditDetails source = details == null ? AuditDetails.empty() : details;
        Set<String> allowed = allowedKeys(action);
        if (success) {
            for (AuditDetail entry : source.entries()) {
                if (!allowed.contains(entry.key())) {
                    // 这是实现侧白名单错误，不是客户端参数错误；统一内部失败并回滚业务。
                    throw new IllegalStateException("动作 " + action
                            + " 不允许详情键 " + entry.key());
                }
            }
            return source;
        }
        return source.retain(allowed);
    }

    private static Set<String> keys(String... extra) {
        LinkedHashSet<String> keys = new LinkedHashSet<>(BASELINE);
        Collections.addAll(keys, extra);
        return Set.copyOf(keys);
    }
}
