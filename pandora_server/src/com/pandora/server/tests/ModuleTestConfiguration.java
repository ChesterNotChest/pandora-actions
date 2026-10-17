package com.pandora.server.tests;

import com.pandora.server.ports.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.*;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import java.util.stream.Collectors;

/** 仅测试源码提供身份事实；不建用户表，不实现登录和密码。 */
@TestConfiguration(proxyBeanMethods=false)
public class ModuleTestConfiguration {
    @Bean @Primary
    TestUsers moduleTestUsers() { return new TestUsers(); }

    public static class TestUsers implements CurrentActorPort, UserFactsPort {
        private static final AtomicLong sequence = new AtomicLong();
        private final Map<Long,UserFact> facts = new ConcurrentHashMap<>();
        private final Map<String,Long> tokens = new ConcurrentHashMap<>();
        public UserFact create(Role role) {
            UserFact user = new UserFact(sequence.incrementAndGet(),role);
            facts.put(user.id(),user); return user;
        }
        public void role(long id, Role role) { facts.put(id,new UserFact(id,role)); }
        public String authorization(UserFact user) {
            String token = "Bearer " + UUID.randomUUID();
            tokens.put(token,user.id()); return token;
        }
        public long authenticatedId(String authorization) {
            Long id = authorization == null ? null : tokens.get(authorization);
            if (id == null) throw new BusinessException("UNAUTHENTICATED",401,"测试身份未认证");
            return id;
        }
        public Optional<UserFact> find(long id) { return Optional.ofNullable(facts.get(id)); }
        public Set<Long> idsWithRoles(Set<Role> roles) {
            return facts.values().stream().filter(u -> roles.contains(u.role()))
                    .map(UserFact::id).collect(Collectors.toSet());
        }
    }
}
