package com.pandora.server.repositories.UserRepository;

import com.pandora.server.requests.UserListRow;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import jakarta.persistence.EntityManager;
import jakarta.persistence.criteria.CriteriaBuilder;
import jakarta.persistence.criteria.CriteriaQuery;
import jakarta.persistence.criteria.Expression;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/** Read-only table query. Items and count are built from the same predicates. */
@Repository
public class UserTableQuery {
    public record Filter(String keyword, String realName, String username, String phone,
                         Set<Position> positions, Set<AccountStatus> statuses,
                         String sortBy, boolean descending,
                         Integer departmentId, Integer teamId, boolean pool) { }

    private final EntityManager entityManager;

    public UserTableQuery(EntityManager entityManager) {
        this.entityManager = entityManager;
    }

    public Page<UserListRow> find(Filter filter, Pageable page) {
        return find(filter, page, false);
    }

    public Page<UserListRow> findOrganizationMembers(Filter filter, Pageable page) {
        return find(filter, page, true);
    }

    private Page<UserListRow> find(Filter filter, Pageable page, boolean organizationMembers) {
        CriteriaBuilder cb = entityManager.getCriteriaBuilder();
        CriteriaQuery<UserListRow> query = cb.createQuery(UserListRow.class);
        Root<User> user = query.from(User.class);

        Subquery<Integer> department = query.subquery(Integer.class);
        Root<Department> d = department.from(Department.class);
        department.select(d.get("deptId")).where(cb.equal(d.get("deptId"), user.get("departmentId")),
                cb.equal(d.get("status"), RecordStatus.ENABLED));
        Subquery<Integer> team = query.subquery(Integer.class);
        Root<Team> t = team.from(Team.class);
        Root<Department> td = team.from(Department.class);
        team.select(t.get("teamId")).where(cb.equal(t.get("teamId"), user.get("teamId")),
                cb.equal(t.get("deptId"), user.get("departmentId")),
                cb.equal(td.get("deptId"), t.get("deptId")),
                cb.equal(t.get("status"), RecordStatus.ENABLED),
                cb.equal(td.get("status"), RecordStatus.ENABLED));
        Predicate enabled = cb.equal(user.get("status"), AccountStatus.ENABLED);
        Expression<Integer> departmentId = cb.<Integer>selectCase()
                .when(cb.and(enabled, cb.exists(department)), user.get("departmentId"))
                .otherwise(cb.nullLiteral(Integer.class));
        Expression<Integer> teamId = cb.<Integer>selectCase()
                .when(cb.and(enabled, cb.exists(team)), user.get("teamId"))
                .otherwise(cb.nullLiteral(Integer.class));
        query.select(cb.construct(UserListRow.class, user.get("id"), user.get("username"),
                user.get("realName"), user.get("position"), user.get("phone"), user.get("mbti"),
                user.get("status"), user.get("avatarObjectKey"), departmentId, teamId));
        query.where(predicates(cb, query, user, filter, organizationMembers));
        Expression<?> order = orderExpression(cb, user, filter.sortBy());
        var primary = filter.descending() ? cb.desc(order) : cb.asc(order);
        if ("userId".equals(filter.sortBy())) query.orderBy(primary);
        else query.orderBy(primary, cb.asc(user.get("id")));

        CriteriaQuery<Long> count = cb.createQuery(Long.class);
        Root<User> counted = count.from(User.class);
        count.select(cb.count(counted)).where(predicates(cb, count, counted, filter, organizationMembers));
        long total = entityManager.createQuery(count).getSingleResult();
        List<UserListRow> rows = entityManager.createQuery(query)
                .setFirstResult(Math.toIntExact(page.getOffset())).setMaxResults(page.getPageSize())
                .getResultList();
        return new PageImpl<>(rows, page, total);
    }

    private static Predicate[] predicates(CriteriaBuilder cb, CriteriaQuery<?> query, Root<User> user,
                                           Filter filter, boolean organizationMembers) {
        List<Predicate> result = new ArrayList<>();
        if (!filter.statuses().isEmpty()) result.add(user.get("status").in(filter.statuses()));
        if (!filter.positions().isEmpty()) result.add(user.get("position").in(filter.positions()));
        if (!filter.keyword().isEmpty()) result.add(cb.or(contains(cb, user, "realName", filter.keyword()),
                contains(cb, user, "username", filter.keyword()), contains(cb, user, "phone", filter.keyword())));
        if (!filter.realName().isEmpty()) result.add(contains(cb, user, "realName", filter.realName()));
        if (!filter.username().isEmpty()) result.add(contains(cb, user, "username", filter.username()));
        if (!filter.phone().isEmpty()) result.add(contains(cb, user, "phone", filter.phone()));
        if (organizationMembers || filter.departmentId() != null || filter.teamId() != null || filter.pool()) {
            // Organization members and pool candidates are current, enabled facts.
            // ALL applies to the personnel table, never to historical membership.
            result.add(cb.equal(user.get("status"), AccountStatus.ENABLED));
            Subquery<Integer> department = query.subquery(Integer.class);
            Root<Department> d = department.from(Department.class);
            department.select(d.get("deptId")).where(cb.equal(d.get("deptId"), user.get("departmentId")),
                    cb.equal(d.get("status"), RecordStatus.ENABLED));
            result.add(cb.not(user.get("position").in(Position.ADMIN, Position.FOUNDER)));
            if (filter.pool()) result.add(cb.not(cb.exists(department)));
            if (filter.departmentId() != null) {
                result.add(cb.equal(user.get("departmentId"), filter.departmentId()));
                result.add(cb.exists(department));
            }
            if (filter.teamId() != null) {
                Subquery<Integer> team = query.subquery(Integer.class);
                Root<Team> t = team.from(Team.class);
                Root<Department> td = team.from(Department.class);
                team.select(t.get("teamId")).where(cb.equal(t.get("teamId"), user.get("teamId")),
                        cb.equal(t.get("deptId"), user.get("departmentId")),
                        cb.equal(td.get("deptId"), t.get("deptId")),
                        cb.equal(t.get("status"), RecordStatus.ENABLED),
                        cb.equal(td.get("status"), RecordStatus.ENABLED));
                result.add(cb.equal(user.get("teamId"), filter.teamId()));
                result.add(cb.exists(team));
            }
        }
        return result.toArray(Predicate[]::new);
    }

    private static Predicate contains(CriteriaBuilder cb, Root<User> user, String field, String text) {
        String escaped = text.toLowerCase(Locale.ROOT).replace("!", "!!").replace("%", "!%").replace("_", "!_");
        return cb.like(cb.lower(cb.coalesce(user.<String>get(field), "")), "%" + escaped + "%", '!');
    }

    private static Expression<?> orderExpression(CriteriaBuilder cb, Root<User> user, String field) {
        if ("position".equals(field)) {
            CriteriaBuilder.Case<String> position = cb.selectCase();
            for (Position value : Position.values()) position.when(cb.equal(user.get("position"), value), value.name());
            return position.otherwise("");
        }
        if ("status".equals(field)) {
            return cb.<String>selectCase().when(cb.equal(user.get("status"), AccountStatus.DISABLED), "DISABLED")
                    .otherwise("ENABLED");
        }
        if ("realName".equals(field) || "username".equals(field) || "phone".equals(field)) {
            return cb.lower(cb.coalesce(user.<String>get(field), ""));
        }
        return user.get("id");
    }
}
