package com.pandora.server.adapters;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.HashSet;
import java.util.Optional;
import java.util.Set;

/**
 * 用户模块向权限模块提供的事实：身份与职位。
 *
 * <p>权限矩阵按 {@code role_name} 判定，取值是 {@link Role}；
 * 用户表记录的职位是 {@link Position}（中文职位名，与数据库 {@code ENUM}
 * 一致）。两者的对应关系只在本类发生一次，<b>服务层不自己拼职位字符串</b>，
 * 否则矩阵的行名与用户表的取值会各说各话。
 *
 * <p>离职（{@code DISABLED}）的人员不再提供事实：他不再能执行受保护操作，
 * 上层的「这个人不存在」与「这个人已离职」对外同为不可见，避免用状态差异
 * 反推账号是否存在。
 */
@Component
public class UserFactsAdapter implements UserFactsPort {

    private final UserRepository users;

    public UserFactsAdapter(UserRepository users) {
        this.users = users;
    }

    @Override
    public Optional<UserFact> find(long id) {
        return users.findById(id)
                .filter(user -> user.getStatus() == AccountStatus.ENABLED)
                .map(UserFactsAdapter::fact);
    }

    @Override
    public Set<Long> idsWithRoles(Set<Role> roles) {
        if (roles == null || roles.isEmpty()) {
            return Set.of();
        }
        Set<Long> ids = new HashSet<>();
        for (Position position : Position.values()) {
            if (roles.contains(position.role())) {
                for (User user : users.findByPosition(position)) {
                    if (user.getStatus() == AccountStatus.ENABLED) {
                        ids.add(user.getId());
                    }
                }
            }
        }
        return ids;
    }

    private static UserFact fact(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }
}
