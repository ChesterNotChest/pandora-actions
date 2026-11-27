package com.pandora.server.services.UserModule;

import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

import java.util.Collection;
import java.util.Map;
import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 用户事实的窄接口。
 *
 * <p><b>⚠️ 归属 {@code backend--user}。</b>组织三模块只需要用户是否存在、职位与姓名三件事，
 * 故作成一个窄接口而不是注入对方的仓储 —— 边界写在类型上，比写在注释里可靠。
 * 用户模块落地后替换实现，调用方不动。
 */
public interface UserFacts {

    /**
     * 该用户是否可以作为一个有效引用。
     *
     * <p>未离职才算有效：把一个已离职的人任命为部门或团队负责人，不是「引用了一个用户」，
     * 而是留下了一条指向已停用账号的关系。
     */
    boolean exists(Long userId);

    /** 该用户及其职位，供权限判定使用；用户不存在或已离职时为空。 */
    Optional<UserFact> findUserFact(Long userId);

    /** 该用户的姓名；用户不存在或已离职时为空。 */
    Optional<String> realNameOf(Long userId);

    /** 批量取姓名，用于集合读取时一次取回负责人姓名，而不是逐条查询。 */
    Map<Long, String> realNamesOf(Collection<Long> userIds);
}
