package com.pandora.server.repositories.shared;

import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;

/**
 * 持久化上下文操作：只包裹既有 {@link EntityManager} 语义，不开启事务。
 *
 * <p>调用方仍负责事务边界与 flush → clear → repair 的顺序；本类只提供
 * refreshIfManaged / flush / clear 三个已有操作，供组织人事与通知共用。
 */
@Repository
public class PersistenceContextRepository {

    private final EntityManager em;

    public PersistenceContextRepository(EntityManager em) {
        this.em = em;
    }

    /** 仅在实体仍被当前上下文管理时刷新，否则跳过。 */
    public void refreshIfManaged(Object value) {
        if (em.contains(value)) {
            em.refresh(value);
        }
    }

    public void flush() {
        em.flush();
    }

    public void clear() {
        em.clear();
    }
}
