package com.pandora.server.ports;

import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import java.util.*;

/** 用户模块只需提供权限判断需要的身份和角色事实。 */
public interface UserFactsPort {
    Optional<UserFact> find(long id);
    Set<Long> idsWithRoles(Set<Role> roles);
}
