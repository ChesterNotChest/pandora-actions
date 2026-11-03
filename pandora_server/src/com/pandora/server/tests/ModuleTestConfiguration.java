package com.pandora.server.tests;

import com.pandora.server.ports.*;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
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

    /**
     * 测试环境的操作者快照：真实 app_user 行优先（审计快照用例会显式落行），
     * 没有落行的测试身份使用稳定的内存快照，避免要求每个既有测试都建用户。
     */
    @Bean @Primary
    AuditActorFactsPort moduleTestAuditActorFacts(TestUsers users, JdbcTemplate jdbc) {
        return id -> {
            List<AuditActorFactsPort.Snapshot> rows = jdbc.query(
                    "select real_name, position_name from app_user where user_id=?",
                    (rs, row) -> new AuditActorFactsPort.Snapshot(
                            id, rs.getString("real_name"), rs.getString("position_name")),
                    id);
            if (!rows.isEmpty()) {
                return Optional.of(rows.get(0));
            }
            return users.find(id).map(fact -> new AuditActorFactsPort.Snapshot(
                    id, "测试用户" + id, label(fact.role())));
        };
    }

    private static String label(Role role) {
        return switch (role) {
            case ADMIN -> "管理员";
            case FOUNDER -> "创始人";
            case DEPARTMENT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长";
            case EMPLOYEE -> "员工";
        };
    }

    public static class TestUsers implements CurrentActorPort, UserFactsPort, CurrentOperatorProvider {
        /** 历史测试身份从 1 开始；测试库不会在构建之间清空，必须避开这段已落库的 ID。 */
        static final long LEGACY_ID_LIMIT = 1_000_000_000L;
        /** 每个 JVM 使用独立的身份命名空间，避免下一次构建复用上一次提交的 journal 行。 */
        private static final long RUN_ID_BASE = ThreadLocalRandom.current().nextLong(
                LEGACY_ID_LIMIT + 1, 1L << 49);
        private static final AtomicLong sequence = new AtomicLong();
        private final Map<Long,UserFact> facts = new ConcurrentHashMap<>();
        private final Map<String,Long> tokens = new ConcurrentHashMap<>();
        private final Map<Long,Set<Long>> managedMembers = new ConcurrentHashMap<>();
        private final ThreadLocal<UserFact> operator = new ThreadLocal<>();
        public UserFact create(Role role) {
            UserFact user = new UserFact(RUN_ID_BASE + sequence.incrementAndGet(),role);
            facts.put(user.id(),user); return user;
        }
        public void role(long id, Role role) { facts.put(id,new UserFact(id,role)); }
        public void remove(long id) { facts.remove(id); }
        /** Explicit organization facts for module fixtures; no role-only cross-team grant. */
        public void manage(UserFact manager, UserFact... members) {
            managedMembers.put(manager.id(), Arrays.stream(members).map(UserFact::id).collect(Collectors.toSet()));
        }
        @Override public Set<Long> subordinateIds(long actorId) {
            var actor=find(actorId);
            if(actor.isEmpty()) return Set.of();
            if(actor.get().role()==Role.ADMIN || actor.get().role()==Role.FOUNDER)
                return UserFactsPort.super.subordinateIds(actorId);
            return managedMembers.getOrDefault(actorId,Set.of()).stream()
                    .filter(id -> find(id).map(target -> com.pandora.server.services.PermissionEvaluator
                            .strictlyHigher(actor.get().role(),target.role())).orElse(false))
                    .collect(Collectors.toSet());
        }
        /** 直接调用服务层时显式指定当前操作者；HTTP 调用仍按 Authorization 解析。 */
        public void actAs(UserFact user) { operator.set(user); }
        public void clearActor() { operator.remove(); }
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
        public void subordinate(long actorId, long targetId) {
            managedMembers.computeIfAbsent(actorId, ignored -> ConcurrentHashMap.newKeySet()).add(targetId);
        }
        @Override
        public UserFact currentOperator() {
            UserFact direct = operator.get();
            if (direct != null) {
                return direct;
            }
            var attributes = RequestContextHolder.getRequestAttributes();
            String authorization = attributes instanceof ServletRequestAttributes request
                    ? request.getRequest().getHeader("Authorization") : null;
            long id = authenticatedId(authorization);
            return find(id).orElseThrow(() ->
                    new BusinessException("UNAUTHENTICATED",401,"测试身份未认证"));
        }
    }
}
