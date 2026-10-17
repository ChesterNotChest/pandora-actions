package com.pandora.server.adapters;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;
import java.util.*;

@Component
public class UnavailableUserFacts implements UserFactsPort {
    private BusinessException unavailable() {
        return new BusinessException("INTERNAL_ERROR",500,"用户事实接口尚未接入");
    }
    public Optional<UserFact> find(long id) { throw unavailable(); }
    public Set<Long> idsWithRoles(Set<Role> roles) { throw unavailable(); }
}
