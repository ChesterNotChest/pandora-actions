package com.pandora.server.services.AdminAuditLogModule;

import com.pandora.server.schema.Comment;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;

import java.time.Instant;
import java.time.LocalDate;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.EmployeeContract;

/**
 * 把业务对象投影成系统日志的操作前/操作后快照。
 *
 * <p>每个投影只取“能解释这次操作”的短字段：状态、名称、归属、计数与时间。
 * 密码、凭据、身份证号、电话、邮箱与长正文不进入快照；正文只保留有界摘要。
 *
 * <p>调用点必须在真正修改实体之前建立 before、修改之后再建立 after。创建操作的
 * before 是空对象；触发式操作（没有可观察的业务新状态，例如改密/重置密码）的
 * after 是空对象。
 */
public final class AuditSnapshots {

    /** 正文摘要上限与旧详情保持一致，避免把长正文带进审计。 */
    public static final int SUMMARY_LENGTH = 80;

    private AuditSnapshots() {
    }

    public static AuditSnapshot user(User user) {
        if (user == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("username", user.getUsername())
                .put("realName", user.getRealName())
                .put("position", name(user.getPosition()))
                .put("status", name(user.getStatus()))
                .put("departmentId", user.getDepartmentId())
                .put("teamId", user.getTeamId())
                .put("birthday", text(user.getBirthday()))
                .put("mbti", user.getMbti());
    }

    public static AuditSnapshot task(Task task, Integer assigneeCount, Integer tagCount) {
        if (task == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("name", task.getName())
                .put("status", name(task.getStatus()))
                .put("startTime", text(task.getStartTime()))
                .put("endTime", text(task.getEndTime()))
                .put("allDay", task.isAllDay())
                .put("completedTime", text(task.getCompletedTime()))
                .put("creatorId", task.getCreatorId())
                .put("departmentId", task.getDepartmentId())
                .put("responsibleUserId", task.getResponsibleUserId())
                .put("assigneeCount", assigneeCount)
                .put("tagCount", tagCount);
    }

    public static AuditSnapshot department(Department department) {
        if (department == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("deptId", department.getDeptId())
                .put("deptName", department.getDeptName())
                .put("leaderId", department.getLeaderId())
                .put("status", name(department.getStatus()));
    }

    public static AuditSnapshot team(Team team) {
        if (team == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("teamId", team.getTeamId())
                .put("teamName", team.getTeamName())
                .put("deptId", team.getDeptId())
                .put("leaderId", team.getLeaderId())
                .put("status", name(team.getStatus()));
    }

    public static AuditSnapshot goal(Goal goal) {
        if (goal == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("title", goal.getContent())
                .put("state", name(goal.getState()))
                .put("creatorId", goal.getCreatorId())
                .put("editedAt", text(goal.getEditedAt()))
                .put("disabled", goal.isDisabled());
    }

    public static AuditSnapshot tag(Tag tag) {
        if (tag == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("name", tag.getContent())
                .put("colorTagHex", tag.getColorTagHex())
                .put("disabled", tag.isDisabled());
    }

    public static AuditSnapshot journal(Journal journal, Integer tagCount, Integer referenceCount) {
        if (journal == null) {
            return AuditSnapshot.empty();
        }
        String contentSummary = summary(journal.getContent());
        AuditSnapshot snapshot = AuditSnapshot.empty()
                .put("businessDate", text(journal.getDate()))
                .put("contentSummary", contentSummary)
                .put("creatorId", journal.getCreatorId())
                .put("tagCount", tagCount)
                .put("referenceCount", referenceCount);
        return contentSummary == null ? snapshot : snapshot.markTruncated();
    }

    public static AuditSnapshot comment(Comment comment) {
        if (comment == null) {
            return AuditSnapshot.empty();
        }
        String contentSummary = summary(comment.getComment());
        AuditSnapshot snapshot = AuditSnapshot.empty()
                .put("commentId", comment.getId())
                .put("contentSummary", contentSummary)
                .put("targetType", name(comment.getTargetType()))
                .put("targetId", comment.getTargetId());
        return contentSummary == null ? snapshot : snapshot.markTruncated();
    }

    /** 客户资料快照刻意不含联系人、电话、地址与备注正文。 */
    public static AuditSnapshot customer(Customer customer) {
        if (customer == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("customerId", customer.getId())
                .put("name", customer.getName())
                .put("customerType", name(customer.getCustomerType()));
    }

    public static AuditSnapshot employeeContract(EmployeeContract contract) {
        if (contract == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("contractId", contract.getId())
                .put("userId", contract.getUserId())
                .put("termType", contract.getTermType())
                .put("startsOn", text(contract.getStartsOn()))
                .put("endsOn", text(contract.getEndsOn()))
                .put("disabled", contract.getDisabledAt() != null);
    }

    public static AuditSnapshot customerUser(CustomerUser relation) {
        if (relation == null) {
            return AuditSnapshot.empty();
        }
        return AuditSnapshot.empty()
                .put("relationId", relation.getId())
                .put("customerId", relation.getCustomerId())
                .put("userId", relation.getUserId())
                .put("canViewContact", relation.isCanViewContact())
                .put("canViewAddress", relation.isCanViewAddress())
                .put("canViewNotes", relation.isCanViewNotes())
                .put("canViewMembership", relation.isCanViewMembership())
                .put("canViewActivityParticipationCount",
                        relation.isCanViewActivityParticipationCount())
                .put("canViewNoWinCount", relation.isCanViewNoWinCount())
                .put("revokeAt", relation.getRevokeAt() == null
                        ? null : relation.getRevokeAt().toString());
    }

    /** 客户对接记录快照：只保留标识、时刻与有界正文摘要，不落正文长文。 */
    public static AuditSnapshot liaison(Liaison liaison) {
        if (liaison == null) {
            return AuditSnapshot.empty();
        }
        String contentSummary = summary(liaison.getContent());
        AuditSnapshot snapshot = AuditSnapshot.empty()
                .put("liaisonId", liaison.getId())
                .put("customerId", liaison.getCustomerId())
                .put("authorUserId", liaison.getAuthorUserId())
                .put("liaisonAt", text(liaison.getLiaisonAt()))
                .put("contentSummary", contentSummary)
                .put("status", name(liaison.getStatus()))
                .put("reviewerUserId", liaison.getReviewerUserId())
                .put("reviewedAt", text(liaison.getReviewedAt()));
        return contentSummary == null ? snapshot : snapshot.markTruncated();
    }

    /**
     * 显式审核专用白名单：只有 liaisonId/decision/reviewerUserId 三键。
     *
     * <p>不得复用 {@link #liaison(Liaison)}，后者会写入正文摘要与作者标识。
     */
    public static AuditSnapshot liaisonReview(long liaisonId, String decision,
                                              long reviewerUserId) {
        return AuditSnapshot.empty()
                .put("liaisonId", liaisonId)
                .put("decision", decision)
                .put("reviewerUserId", reviewerUserId);
    }

    /** 成员关系（部门成员/团队成员）的前后快照。 */
    public static AuditSnapshot membership(String scope, Object scopeId, Object memberId,
                                           Object role) {
        return AuditSnapshot.empty()
                .put("scope", scope)
                .put("scopeId", scopeId)
                .put("memberId", memberId)
                .put("memberRole", role);
    }

    /** 把任意文本截成安全摘要；空值时返回 null，不写空壳字段。 */
    public static String summary(String text) {
        if (text == null) {
            return null;
        }
        String trimmed = text.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        // Even a short body must not be persisted verbatim as an audit summary.
        int length = trimmed.codePointCount(0, trimmed.length());
        int end = trimmed.offsetByCodePoints(0, Math.min(length - 1, SUMMARY_LENGTH - 1));
        return trimmed.substring(0, end) + "…";
    }

    private static String name(Enum<?> value) {
        return value == null ? null : value.name();
    }

    private static String text(LocalDate value) {
        return value == null ? null : value.toString();
    }

    private static String text(Instant value) {
        return value == null ? null : value.toString();
    }
}
