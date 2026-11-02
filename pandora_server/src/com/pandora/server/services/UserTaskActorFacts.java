package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;

/**
 * {@link TaskActorFacts} 的生产实现：职位与账号集合来自用户模块的共享事实。
 *
 * <p>本类不保存任何「用户标识 → 职位」配置，也不读取请求头。身份由
 * {@code CurrentActorPort} 与 {@code PermissionService} 解析；这里只把
 * {@link UserFactsPort} 给出的 {@link UserFact} 翻译成任务模块需要的层级与账号事实。
 * 认不出来的用户按员工处理 —— 认不出来的人不应比员工更宽。
 *
 * <p>创建是否需审核仍只看职位；实际审核和查看范围同时使用共享端口给出的
 * 当前有效组织下级，不能由纯职位比较或实际账号数量代替。
 *
 * <p>层级与 {@link PermissionEvaluator#strictlyHigher(Role, Role)} 同源：
 * 管理员与创始人同级，二者之上没有更高层；员工之下没有更低层。
 *
 * <p>见 openspec/specs/backend--task/spec.md 与
 * openspec/specs/backend--role-permission/spec.md。
 */
@Component
public class UserTaskActorFacts implements TaskActorFacts {

    private final UserFactsPort users;

    public UserTaskActorFacts(UserFactsPort users) {
        this.users = users;
    }

    @Override
    public Role roleOf(long userId) {
        return users.find(userId).map(UserFact::role).orElse(Role.EMPLOYEE);
    }

    @Override
    public Optional<UserFact> findUserFact(long userId) {
        return users.find(userId);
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
        return users.isSubordinate(actorUserId, otherUserId);
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        return users.subordinateIds(userId).stream().sorted().toList();
    }

}
