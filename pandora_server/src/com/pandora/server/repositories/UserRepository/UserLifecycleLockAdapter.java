package com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;

import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.User;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * 用户生命周期行锁的数据库实现。
 *
 * <p>用 {@link UserRepository#lockById(long)} 的真实 no-op UPDATE 取得行锁；
 * 不存在用户影响 0 行，不创建记录，也不向调用方泄露存在性。随后重新读取并
 * {@link EntityManager#refresh(Object)} 已缓存实体，确保同一持久化上下文里拿到的
 * 职位/状态是锁后当前事实，而不是锁前快照。
 *
 * <p>必须在调用方已有写事务内执行（{@link Propagation#MANDATORY}）；没有事务
 * 直接失败，不静默退化成进程内锁或空操作。
 */
@Component
public class UserLifecycleLockAdapter implements UserLifecycleLockPort {

    private final UserRepository users;
    private final EntityManager entityManager;

    public UserLifecycleLockAdapter(UserRepository users, EntityManager entityManager) {
        this.users = users;
        this.entityManager = entityManager;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void lock(long id) {
        users.lockById(id);
        User cached = entityManager.find(User.class, id);
        if (cached != null) {
            // no-op UPDATE 已取得行锁；refresh 用当前读覆盖 JPA 一级缓存。
            entityManager.refresh(cached);
        }
    }
}
