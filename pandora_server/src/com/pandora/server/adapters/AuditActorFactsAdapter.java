package com.pandora.server.adapters;

import com.pandora.server.ports.AuditActorFactsPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * 从用户表读取审计写入时的姓名与职位。
 *
 * <p>这里刻意不按 ENABLED 过滤：审计记录的是认证身份在操作当刻的事实，
 * 即使同一请求随后停用了该账号，快照也不应退化为“用户不存在”。
 */
@Component
@Transactional(readOnly = true)
public class AuditActorFactsAdapter implements AuditActorFactsPort {

    private final UserRepository users;

    public AuditActorFactsAdapter(UserRepository users) {
        this.users = users;
    }

    @Override
    public java.util.Optional<Snapshot> find(long userId) {
        return users.findById(userId)
                .map(user -> new Snapshot(user.getId(), user.getRealName(), user.getPosition().label()));
    }
}
