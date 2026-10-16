package com.pandora.server.services;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/**
 * {@link TaskActorFacts} 的临时实现：操作者与其职位来自部署配置。
 *
 * <h2>⚠️ 临时实现 —— 替换前不得进入 master</h2>
 *
 * <p>本类存在的唯一理由是 {@code backend--user} 与 {@code backend--role-permission}
 * 尚未实现。它把「用户标识 → 职位」写进配置，把矩阵中任务两列写成本类的静态表。
 * <b>其中没有任何一项是需求的权威来源</b>，权威来源是那两份规格。
 *
 * <p>替换方式：本类实现改为注入用户模块与权限模块的服务层实现，
 * {@link TaskActorFacts} 的三个方法体换成对它们的调用，接口与调用方都不动。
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
 * <p>职位取值与层级判据见 {@code backend--role-permission}；未知用户按员工处理。
 *
 * <p>另见根目录 {@code QUESTIONS.md} 中关于该接缝的登记条目。
 */
@Component
@ConfigurationProperties(prefix = "pandora.task")
public class ConfiguredTaskActorFacts implements TaskActorFacts {

    /** 职位取值 —— 镜像 {@code backend--user} 的职位集合，仅在本临时实现内使用。 */
    private static final String ADMIN = "ADMIN";
    private static final String FOUNDER = "FOUNDER";
    private static final String DEPARTMENT_HEAD = "DEPARTMENT_HEAD";
    private static final String TEAM_LEAD = "TEAM_LEAD";
    private static final String EMPLOYEE = "EMPLOYEE";

    /**
     * 职位层级：管理员 = 创始人 &gt; 部门老总 &gt; 团队长 &gt; 员工。
     *
     * <p>管理员与创始人同级（不互为下级），但两者在矩阵中的任务看一列并不同格 ——
     * 故本表给层级，而准则另由下面的两张表给出，不由层级推导。
     */
    private static final Map<String, Integer> LEVELS = Map.of(
            EMPLOYEE, 0,
            TEAM_LEAD, 1,
            DEPARTMENT_HEAD, 2,
            FOUNDER, 3,
            ADMIN, 3);

    /** 矩阵「任务 看」一列。 */
    private static final Map<String, Grant> VIEW_GRANTS = Map.of(
            ADMIN, Grant.MNG,
            FOUNDER, Grant.HIE,
            DEPARTMENT_HEAD, Grant.HIE,
            TEAM_LEAD, Grant.HIE,
            EMPLOYEE, Grant.HIE);

    /** 矩阵「任务 增改」一列。团队长与员工用创建者准则，不用「自己或下级」。 */
    private static final Map<String, Grant> EDIT_GRANTS = Map.of(
            ADMIN, Grant.MNG,
            FOUNDER, Grant.MNG,
            DEPARTMENT_HEAD, Grant.HIE,
            TEAM_LEAD, Grant.CRT,
            EMPLOYEE, Grant.CRT);

    /** 用户标识 → 职位名。未登记的标识按员工处理。 */
    private Map<Long, String> actors = new LinkedHashMap<>();

    public Map<Long, String> getActors() {
        return actors;
    }

    public void setActors(Map<Long, String> actors) {
        this.actors = actors;
    }

    @Override
    public Grant grantFor(long userId, Operation operation) {
        Map<String, Grant> table = operation == Operation.VIEW ? VIEW_GRANTS : EDIT_GRANTS;
        return table.getOrDefault(roleOf(userId), Grant.CRT);
    }

    @Override
    public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
        return levelOf(actorUserId) > levelOf(otherUserId);
    }

    @Override
    public boolean existsAccountStrictlyHigherThan(long userId) {
        int level = levelOf(userId);
        return actors.values().stream()
                .map(LEVELS::get)
                .filter(Objects::nonNull)
                .anyMatch(actorLevel -> actorLevel > level);
    }

    private String roleOf(long userId) {
        return actors.getOrDefault(userId, EMPLOYEE);
    }

    @Override
    public int levelOf(long userId) {
        return LEVELS.getOrDefault(roleOf(userId), LEVEL_EMPLOYEE);
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        int level = levelOf(userId);
        return actors.entrySet().stream()
                .filter(entry -> LEVELS.getOrDefault(entry.getValue(), LEVEL_EMPLOYEE) < level)
                .map(Map.Entry::getKey)
                .sorted()
                .toList();
    }
}
