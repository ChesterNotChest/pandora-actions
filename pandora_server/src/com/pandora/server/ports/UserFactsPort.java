package com.pandora.server.ports;

import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import java.util.*;

/** 用户模块只需提供权限判断需要的身份和角色事实。 */
public interface UserFactsPort {
    Optional<UserFact> find(long id);

    /**
     * 绕过持久化上下文一级缓存，读取当前已提交的用户事实。
     *
     * <p>生产实现用标量投影做当前读；内存测试实现可退化为 {@link #find(long)}。
     * 用于“已取得用户行锁后复核创建人/操作者是否仍有效”的路径。
     */
    default Optional<UserFact> findFresh(long id) {
        return find(id);
    }

    Set<Long> idsWithRoles(Set<Role> roles);
}
