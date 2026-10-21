package com.pandora.server.tests;

import com.pandora.server.ports.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.*;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.atomic.AtomicLong;
import java.util.stream.Collectors;

/** 仅测试源码提供身份事实；不建用户表，不实现登录和密码。 */
@TestConfiguration(proxyBeanMethods=false)
public class ModuleTestConfiguration {
    @Bean @Primary
    TestUsers moduleTestUsers() { return new TestUsers(); }

    public static class TestUsers implements CurrentActorPort, UserFactsPort {
        /** 历史测试身份从 1 开始；测试库不会在构建之间清空，必须避开这段已落库的 ID。 */
        static final long LEGACY_ID_LIMIT = 1_000_000_000L;
        /** 每个 JVM 使用独立的身份命名空间，避免下一次构建复用上一次提交的 journal 行。 */
        private static final long RUN_ID_BASE = ThreadLocalRandom.current().nextLong(
                LEGACY_ID_LIMIT + 1, 1L << 49);
        private static final AtomicLong sequence = new AtomicLong();
        private final Map<Long,UserFact> facts = new ConcurrentHashMap<>();
        private final Map<String,Long> tokens = new ConcurrentHashMap<>();
        public UserFact create(Role role) {
            UserFact user = new UserFact(RUN_ID_BASE + sequence.incrementAndGet(),role);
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
