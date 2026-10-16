package com.pandora.server.repositories;

import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import org.springframework.data.repository.Repository;

import java.util.List;

/**
 * 职位—权限关系表的数据访问。
 *
 * <p><b>⚠️ 这是依赖投影的仓储，不是权限模块的仓储。</b>只提供「取某职位的全部有效配置」
 * 这一项只读能力。为什么按职位一次取回、而不是按权限实体名精确匹配：权限实体名的前缀
 * 就是放行准则本身，按名字查等于先假定答案。取回后由服务层拆三段，再按「资源 + 操作」
 * 找到唯一的准则，并在出现两个准则时报配置错误而不是按顺序取第一个。
 *
 * <p>只有查询方法：组织模块不修改权限配置。
 */
public interface RolePermissionRepository extends Repository<RolePermission, Integer> {

    /** 某职位下仍有效的全部权限配置。 */
    List<RolePermission> findByRoleNameAndStatus(PositionName roleName, RecordStatus status);
}
