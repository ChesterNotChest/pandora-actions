package com.pandora.server.services.UserDepartmentModule;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.UserNamesPort;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
/** 适配共享用户事实，不直接访问用户表。 */
@Component
public class OrganizationUserFacts implements UserFacts {
    private final UserFactsPort users;
    private final UserNamesPort names;
    public OrganizationUserFacts(UserFactsPort users, UserNamesPort names) { this.users = users; this.names = names; }
    public boolean exists(Long id) { return findUserFact(id).isPresent(); }
    public Optional<UserFact> findUserFact(Long id) { return id == null ? Optional.empty() : users.find(id.longValue()); }
    public Optional<String> realNameOf(Long id) {
        return id == null ? Optional.empty() : Optional.ofNullable(realNamesOf(List.of(id)).get(id));
    }
    public Map<Long, String> realNamesOf(Collection<Long> ids) {
        return ids.isEmpty() ? Map.of() : names.realNamesOf(ids);
    }
}
