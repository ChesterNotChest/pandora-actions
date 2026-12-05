package com.pandora.server.services.RolePermissionModule;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.Role;

import java.util.List;
import java.util.Objects;
import java.util.function.BiPredicate;

/** 仅判定配置准则；日期、组织维护范围和状态由资源所属模块继续核验。 */
public final class PermissionEvaluator {
    private PermissionEvaluator() { }

    /** 身份和职位由服务端用户存储提供，不能由请求体构造。 */
    public record UserFact(long id, Role role) {
        public UserFact {
            if (id <= 0) throw new IllegalArgumentException("用户标识无效");
            Objects.requireNonNull(role);
        }
    }

    /** direct 为创建者/负责人/持有者；associated 为所属模块验证的关联用户。 */
    public record ResourceFacts(UserFact direct, List<UserFact> associated) {
        public ResourceFacts {
            associated = List.copyOf(associated);
        }

        public static ResourceFacts ownedBy(UserFact direct) {
            return new ResourceFacts(Objects.requireNonNull(direct), List.of());
        }
    }

    public static boolean allows(UserFact actor, PermissionCriterion criterion, ResourceFacts facts) {
        return allows(actor, criterion, facts, (actorId, anchorId) -> false);
    }

    /**
     * @param anchorHit {@code (viewerId, anchorId)}：viewer 是否为锚点本人或其
     *                 当前有效祖先。只由组织树原语提供，不在此比较职位/权限组。
     */
    public static boolean allows(UserFact actor, PermissionCriterion criterion, ResourceFacts facts,
                                 BiPredicate<Long, Long> anchorHit) {
        Objects.requireNonNull(actor);
        Objects.requireNonNull(criterion);
        Objects.requireNonNull(facts);
        Objects.requireNonNull(anchorHit);
        return switch (criterion) {
            case mng -> true;
            case stp -> false;
            case crt -> isSelf(actor, facts.direct());
            case slf -> isSelf(actor, facts.direct())
                    || facts.associated().stream().anyMatch(user -> isSelf(actor, user));
            case hie -> anchorOrSelf(actor, facts.direct(), anchorHit)
                    || facts.associated().stream()
                            .anyMatch(user -> anchorOrSelf(actor, user, anchorHit));
        };
    }

    public static boolean canAudit(UserFact actor, UserFact creator) {
        return canAudit(actor, creator, (actorId, creatorId) -> false);
    }

    public static boolean canAudit(UserFact actor, UserFact creator, BiPredicate<Long, Long> subordinate) {
        return actor.id() != creator.id() && strictlyHigher(actor.role(), creator.role())
                && subordinate.test(actor.id(), creator.id());
    }

    public static boolean canEnterAdmin(Role currentRole) {
        return Objects.requireNonNull(currentRole) == Role.ADMIN;
    }

    public static boolean canConfigureCompanyTasks(Role currentRole) {
        return currentRole == Role.ADMIN || currentRole == Role.FOUNDER;
    }

    public static boolean strictlyHigher(Role actor, Role other) {
        return rank(actor) > rank(other);
    }

    private static boolean isSelf(UserFact actor, UserFact other) {
        return other != null && actor.id() == other.id();
    }

    /** hier 的每个锚点都由组织树原语判定：viewer 命中锚点本人或其祖先；无树入口不把“本人”直接放行。 */
    private static boolean anchorOrSelf(UserFact actor, UserFact anchor,
                                        BiPredicate<Long, Long> anchorHit) {
        return anchor != null && anchorHit.test(actor.id(), anchor.id());
    }

    private static int rank(Role role) {
        return switch (Objects.requireNonNull(role)) {
            case ADMIN, FOUNDER -> 4;
            case DEPARTMENT_HEAD -> 3;
            case TEAM_LEAD -> 2;
            case EMPLOYEE -> 1;
        };
    }
}
