package com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserRepository.UserNamesAdapter;

import com.pandora.server.services.UserModule.UserNamesPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Component;

import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * {@link UserNamesPort} 的生产实现：从用户表批量读取有效用户姓名。
 *
 * <p>离职用户不返回姓名 —— 既不是有效用户，也不该出现在新的组织关系展示里。
 * 本适配器只提供姓名这一项事实，不暴露用户资料、职位或口令。
 *
 * <p>见 {@code backend--team} 的详情字段与 {@code backend--user} 的用户事实边界。
 *
 * <p>本适配器不自开只读事务：读取事务由既有 Service 读取入口覆盖（design.md §3）；
 * 用户锁适配器的 {@code MANDATORY} 传播不受影响。
 */
@Component
public class UserNamesAdapter implements UserNamesPort {

    private final UserRepository users;

    public UserNamesAdapter(UserRepository users) {
        this.users = users;
    }

    @Override
    public Map<Long, String> realNamesOf(Collection<Long> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return Map.of();
        }
        Set<Long> ids = userIds.stream()
                .filter(Objects::nonNull)
                .collect(Collectors.toUnmodifiableSet());
        if (ids.isEmpty()) {
            return Map.of();
        }
        Map<Long, String> names = new LinkedHashMap<>();
        for (User user : users.findByIdInAndStatus(ids, AccountStatus.ENABLED)) {
            names.put(user.getId(), user.getRealName());
        }
        return Map.copyOf(names);
    }
}
