package com.pandora.server.services.UserModule;


import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
/** 通过共享 CurrentActorPort 与 UserFactsPort 取得认证身份。 */
@Component
public class AuthenticatedCurrentOperatorProvider implements CurrentOperatorProvider {
    private final PermissionService permissions;
    public AuthenticatedCurrentOperatorProvider(PermissionService permissions) { this.permissions = permissions; }
    @Override public UserFact currentOperator() {
        var attributes = RequestContextHolder.getRequestAttributes();
        String authorization = attributes instanceof ServletRequestAttributes request
                ? request.getRequest().getHeader("Authorization") : null;
        return permissions.currentActor(authorization);
    }
}
