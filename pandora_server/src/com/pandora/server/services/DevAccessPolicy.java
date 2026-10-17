package com.pandora.server.services;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Component;

/**
 * 开发用越权判定：一律放行。
 *
 * <p><b>这是空壳，不是授权。</b>它让用户与报告两个模块在权限模块就位前可以
 * 联调，同时把判定位置钉在服务层的调用点上 —— 权限模块就位后换掉本类即可。
 *
 * <p>代价必须写在明处：在本实现下，<b>任何被解析出的身份都能改他人资料、
 * 办理离职、重置他人口令、读取他人报告</b>。它只在认证模块与权限模块都尚未
 * 接线的开发环境成立，生产环境不得使用。
 */
@Component
public class DevAccessPolicy implements AccessPolicy {

    @Override
    public void requireView(User actor, Long ownerId, Position ownerPosition, String message) {
        // 空壳：见类注释。权限模块的实现在这里判「职位 × 资源 × 操作」。
    }

    @Override
    public void requireEdit(User actor, Long ownerId, Position ownerPosition, String message) {
        // 空壳：见类注释。
    }

    @Override
    public void requireAdministrator(User actor, String message) {
        // 空壳：见类注释。「只有管理员可以录入人员」这类规则也归权限模块。
    }
}
