package com.pandora.server.tests.UserTest;



import com.pandora.server.tests.shared.EntityIds;
import com.pandora.server.requests.UserListRow;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 用户仓储的内存实现，用于在没有数据库的情况下测服务层。
 *
 * <p><b>它继承的是接口的默认方法</b>，因此测试跑的正是生产代码里那套口令
 * 散列入口 —— 不是另写一份替身逻辑。这一点很重要：若假仓储自己实现散列，
 * 测过的就不是真东西。
 */
public class InMemoryUserRepository implements UserRepository {

    private final Map<Long, User> byId = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();
    private int statusKeywordCalls;

    /** Legacy lifecycle/HTTP fixtures only; real table predicates use SQLite/MySQL tests. */
    public com.pandora.server.repositories.UserRepository.UserRepository.UserTableQuery tableQuery() {
        var query = org.mockito.Mockito.mock(
                com.pandora.server.repositories.UserRepository.UserRepository.UserTableQuery.class);
        org.mockito.Mockito.when(query.find(org.mockito.ArgumentMatchers.any(),
                org.mockito.ArgumentMatchers.any())).thenAnswer(call -> {
            var filter = call.<com.pandora.server.repositories.UserRepository.UserRepository.UserTableQuery.Filter>getArgument(0);
            if (!filter.realName().isEmpty() || !filter.username().isEmpty() || !filter.phone().isEmpty()
                    || !filter.positions().isEmpty() || !filter.sortBy().equals("userId") || filter.descending()
                    || filter.departmentId() != null || filter.teamId() != null || filter.pool()) {
                throw new UnsupportedOperationException("Use real database fixtures for table/organization predicates");
            }
            String literal = filter.keyword().replace("!", "!!").replace("%", "!%").replace("_", "!_");
            return findByStatusFilterAndKeyword(filter.statuses().isEmpty(),
                    filter.statuses().stream().findFirst().orElse(AccountStatus.ENABLED), literal, call.getArgument(1));
        });
        return query;
    }

    @Override
    public <S extends User> S save(S entity) {
        if (EntityIds.read(entity, "id") == null) {
            EntityIds.assign(entity, "id", sequence.incrementAndGet());
            // 建库时由 DEFAULT CURRENT_TIMESTAMP 盖章，这里照着做。
            EntityIds.assign(entity, "createdAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        }
        // updated_at 随更新自动刷新的行为也照搬。
        EntityIds.assign(entity, "updatedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        byId.put(EntityIds.read(entity, "id"), entity);
        return entity;
    }

    @Override
    public Optional<User> findById(Long id) {
        return Optional.ofNullable(byId.get(id));
    }

    @Override
    public List<Object[]> findFreshScalar(long id, AccountStatus status) {
        User user = byId.get(id);
        if (user == null || user.getStatus() != status) {
            return List.of();
        }
        return List.<Object[]>of(new Object[]{user.getId(), user.getPosition()});
    }

    @Override
    public List<Object[]> findFreshScalarRows(java.util.Collection<Long> ids, AccountStatus status) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Object[]> result = new ArrayList<>();
        for (Long id : ids) {
            User user = byId.get(id);
            if (user != null && user.getStatus() == status) {
                result.add(new Object[]{user.getId(), user.getPosition()});
            }
        }
        return result;
    }

    @Override
    public Optional<UserRepository.ScalarRecord> findFreshIdentity(
            long id, AccountStatus status) {
        User user = byId.get(id);
        if (user == null || user.getStatus() != status) {
            return Optional.empty();
        }
        return Optional.of(new UserRepository.ScalarRecord(
                user.getId(), user.getPosition()));
    }

    @Override
    public Optional<Integer> effectiveTeamIdInDepartment(Long userId, Integer departmentId) {
        throw new UnsupportedOperationException("Use the real repository with organization fixtures for effective membership");
    }

    @Override
    public boolean existsById(Long id) {
        return byId.containsKey(id);
    }

    @Override
    public List<User> findAll() {
        return new ArrayList<>(byId.values());
    }

    @Override
    public long count() {
        return byId.size();
    }

    @Override
    public Optional<User> findByUsername(String username) {
        return byId.values().stream()
                .filter(user -> user.getUsername().equals(username))
                .findFirst();
    }

    @Override
    public boolean existsByUsername(String username) {
        return findByUsername(username).isPresent();
    }

    @Override
    public boolean existsByIdCard(String idCard) {
        // 内存替身按仓储语义回答「这个号码是否已被占用」，不做形状校验。
        return byId.values().stream()
                .anyMatch(user -> idCard != null && idCard.equals(user.getIdCard()));
    }

    @Override
    public int lockById(long id) {
        // 内存替身没有数据库行锁；只按仓储语义回答影响行数。
        return byId.containsKey(id) ? 1 : 0;
    }

    @Override
    public List<Object[]> findFreshLoginFactRows(long userId) {
        User user = byId.get(userId);
        if (user == null) {
            return List.of();
        }
        return List.<Object[]>of(new Object[]{user.getId(), user.getPosition(),
                user.getStatus(), user.getPasswordHash()});
    }

    @Override
    public int replacePasswordHashIfCurrent(long userId, String expectedHash, String newHash,
                                            Instant updatedAt) {
        User user = byId.get(userId);
        if (user == null || !java.util.Objects.equals(user.getPasswordHash(), expectedHash)) {
            return 0;
        }
        user.setPasswordHash(newHash);
        EntityIds.assign(user, "updatedAt", updatedAt);
        return 1;
    }

    @Override
    public Page<User> findByStatus(AccountStatus status, Pageable pageable) {
        List<User> matched = byId.values().stream()
                .filter(user -> user.getStatus() == status)
                .sorted(Comparator.comparing(User::getId))
                .toList();
        return page(matched, pageable);
    }

    @Override
    public Page<UserListRow> findByStatusFilterAndKeyword(boolean allStatuses, AccountStatus status,
                                                          String keyword, Pageable pageable) {
        statusKeywordCalls++;
        String needle = unescapeLike(keyword == null ? "" : keyword).toLowerCase(Locale.ROOT);
        List<User> matched = byId.values().stream()
                .filter(user -> allStatuses || user.getStatus() == status)
                .filter(user -> needle.isEmpty()
                        || containsIgnoreCase(user.getRealName(), needle)
                        || containsIgnoreCase(user.getUsername(), needle)
                        || containsIgnoreCase(user.getPhone(), needle))
                .sorted(Comparator.comparing(User::getId))
                .toList();
        return page(matched, pageable).map(UserListRow::of);
    }

    public int statusKeywordCalls() {
        return statusKeywordCalls;
    }

    @Override
    public Page<UserListRow> searchByStatus(AccountStatus status, String keyword, Pageable pageable) {
        String wanted = keyword.toLowerCase();
        List<User> matched = byId.values().stream()
                .filter(user -> user.getStatus() == status)
                .filter(user -> user.getUsername().toLowerCase().contains(wanted)
                        || user.getRealName().toLowerCase().contains(wanted)
                        || (user.getPhone() != null && user.getPhone().toLowerCase().contains(wanted)))
                .sorted(Comparator.comparing(User::getId))
                .toList();
        int from = Math.min(pageable.getPageNumber() * pageable.getPageSize(), matched.size());
        int to = Math.min(from + pageable.getPageSize(), matched.size());
        return new PageImpl<>(matched.subList(from, to), pageable, matched.size()).map(UserListRow::of);
    }

    @Override
    public List<User> findByIdInAndStatus(java.util.Collection<Long> ids, AccountStatus status) {
        return byId.values().stream()
                .filter(user -> ids.contains(user.getId()))
                .filter(user -> user.getStatus() == status)
                .toList();
    }

    @Override
    public List<User> findByPosition(Position position) {
        return byId.values().stream().filter(user -> user.getPosition() == position).toList();
    }

    @Override
    public long countByStatus(AccountStatus status) {
        return byId.values().stream().filter(user -> user.getStatus() == status).count();
    }

    private static Page<User> page(List<User> matched, Pageable pageable) {
        int from = Math.min(pageable.getPageNumber() * pageable.getPageSize(), matched.size());
        int to = Math.min(from + pageable.getPageSize(), matched.size());
        return new PageImpl<>(matched.subList(from, to), pageable, matched.size());
    }

    private static boolean containsIgnoreCase(String value, String needle) {
        return value != null && value.toLowerCase(Locale.ROOT).contains(needle);
    }

    /** 还原服务层为 LIKE 添加的 {@code !} 转义，只用于内存替身的字面包含判断。 */
    private static String unescapeLike(String keyword) {
        if (keyword.indexOf('!') < 0) {
            return keyword;
        }
        StringBuilder out = new StringBuilder(keyword.length());
        for (int i = 0; i < keyword.length(); i++) {
            char current = keyword.charAt(i);
            if (current == '!' && i + 1 < keyword.length()) {
                out.append(keyword.charAt(++i));
            } else {
                out.append(current);
            }
        }
        return out.toString();
    }

    @Override public Optional<User> findByIdCard(String id) {return byId.values().stream().filter(u->id!=null&&id.equals(u.getIdCard())).findFirst();}
    @Override public List<User> findByDepartmentIdOrderByIdAsc(Integer id) {return byId.values().stream().filter(u->java.util.Objects.equals(id,u.getDepartmentId())).toList();}
    @Override public List<User> findByTeamIdOrderByIdAsc(Integer id) {return byId.values().stream().filter(u->java.util.Objects.equals(id,u.getTeamId())).toList();}
    @Override public Page<UserListRow> findOrganizationMembers(Integer departmentId,Integer teamId,boolean pool,String keyword,Pageable pageable) {
        String needle=unescapeLike(keyword==null?"":keyword).toLowerCase(Locale.ROOT);
        var found=byId.values().stream().filter(User::isActive)
            .filter(u->u.getPosition()!=Position.ADMIN && u.getPosition()!=Position.FOUNDER)
            .filter(u->departmentId==null||java.util.Objects.equals(u.getDepartmentId(),departmentId))
            .filter(u->teamId==null||java.util.Objects.equals(u.getTeamId(),teamId))
            .filter(u->!pool||(u.getDepartmentId()==null && u.getTeamId()==null))
            .filter(u->needle.isEmpty()||containsIgnoreCase(u.getRealName(),needle)||containsIgnoreCase(u.getUsername(),needle)||containsIgnoreCase(u.getPhone(),needle))
            .sorted(Comparator.comparing(User::getId)).toList();
        return page(found,pageable).map(UserListRow::of);
    }
}
