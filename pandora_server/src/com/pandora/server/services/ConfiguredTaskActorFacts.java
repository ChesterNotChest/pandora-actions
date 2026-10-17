package com.pandora.server.services;

import com.pandora.server.schema.Role;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * {@link TaskActorFacts} 的临时实现：操作者与其职位来自部署配置。
 *
 * <h2>⚠️ 临时实现 —— 替换前不得进入 master</h2>
 *
 * <p>本类存在的唯一理由是用户模块尚未实现。它把「用户标识 → 职位」写进配置，
 * <b>但不再持有权限矩阵</b>：矩阵由 {@code role_permission} 表经
 * {@link PermissionCriteria} 读取，本类只回答「这个人是什么职位」。
 *
 * <p>替换方式：本类实现改为注入用户模块的服务层实现，接口与调用方都不动。
 *
 * <p>配置形如：
 * <pre>
 * pandora:
 *   task:
 *     actors:
 *       1: ADMIN
 *       2: DEPARTMENT_HEAD
 *       3: EMPLOYEE
 * </pre>
 *
 * <p>职位取值与 {@code backend--user} 的职位集合一致；未知用户按员工处理。
 * 层级判据与 {@code PermissionEvaluator.strictlyHigher} 同源（管理员与创始人同级），
 * 不再另写一份比较表。
 *
 * <p>另见根目录 {@code QUESTIONS.md} Q-78 与 Q-91。
 */
@Component
@ConfigurationProperties(prefix = "pandora.task")
public class ConfiguredTaskActorFacts implements TaskActorFacts {

    /** 用户标识 → 职位名。未登记的标识按员工处理。 */
    private Map<Long, String> actors = new LinkedHashMap<>();

    public Map<Long, String> getActors() {
        return actors;
    }

    public void setActors(Map<Long, String> actors) {
        this.actors = actors;
    }

    @Override
    public Role roleOf(long userId) {
        String configured = actors.get(userId);
        if (configured == null) {
            return Role.EMPLOYEE;
        }
        try {
            return Role.valueOf(configured);
        } catch (IllegalArgumentException ex) {
            // 配置写错时按员工处理：认不出来的人不应比员工更宽。
            return Role.EMPLOYEE;
        }
    }

    @Override
    public int levelOf(long userId) {
        return switch (roleOf(userId)) {
            case ADMIN, FOUNDER -> LEVEL_ADMIN;
            case DEPARTMENT_HEAD -> LEVEL_DEPARTMENT_HEAD;
            case TEAM_LEAD -> LEVEL_TEAM_LEAD;
            case EMPLOYEE -> LEVEL_EMPLOYEE;
        };
    }

    @Override
    public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
        return PermissionEvaluator.strictlyHigher(roleOf(actorUserId), roleOf(otherUserId));
    }

    @Override
    public boolean existsAccountStrictlyHigherThan(long userId) {
        int level = levelOf(userId);
        return actors.keySet().stream()
                .anyMatch(candidate -> levelOf(candidate) > level);
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        int level = levelOf(userId);
        return actors.keySet().stream()
                .filter(candidate -> levelOf(candidate) < level)
                .sorted()
                .toList();
    }
}
