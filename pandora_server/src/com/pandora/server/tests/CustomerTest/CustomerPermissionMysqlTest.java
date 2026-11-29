package com.pandora.server.tests.CustomerTest;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionRule;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * cust / memb 权限矩阵增量与既有八类资源后缀回归。
 *
 * <p>真实读取 V53 之后的 {@code role_permission}：既有 75 格保持不变，
 * 新增 8 格（创始人 cust/memb 四种操作 + 四个非创始人 cust view）。
 * slf 的客户范围只认显式 customer_user，不沿组织层级继承。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
public class CustomerPermissionMysqlTest {

    @Autowired
    PermissionService permissions;
    @Autowired
    JdbcTemplate jdbc;

    @Test
    @DisplayName("后缀取值：既有八类保留，cust/memb 已登记且 audt 仍只读")
    void resourceSuffixesIncludeNewBusinessResources() {
        assertEquals(Set.of("user", "task", "dept", "team", "jrnl", "airp", "goal", "audt", "cust", "memb"),
                java.util.Arrays.stream(PermissionResource.values())
                        .map(Enum::name).collect(java.util.stream.Collectors.toSet()));
        assertEquals(PermissionResource.cust, PermissionRule.parse("mng:view:cust").resource());
        assertEquals(PermissionResource.memb, PermissionRule.parse("mng:edit:memb").resource());
        assertEquals(PermissionResource.audt, PermissionRule.parse("mng:view:audt").resource());
        assertEquals(PermissionOperation.view, PermissionRule.parse("mng:view:audt").operation());
        assertEquals(PermissionCriterion.mng, PermissionRule.parse("mng:view:audt").criterion());
    }

    @Test
    @DisplayName("既有后缀含义不变：task / jrnl 等原语义不因新增 cust、memb 改变")
    void existingSuffixMeaningsRemainUnchanged() {
        assertRule("hie:edit:task", PermissionCriterion.hie, PermissionOperation.edit, PermissionResource.task);
        assertRule("slf:edit:jrnl", PermissionCriterion.slf, PermissionOperation.edit, PermissionResource.jrnl);
        assertRule("mng:view:user", PermissionCriterion.mng, PermissionOperation.view, PermissionResource.user);
        assertRule("crt:edit:dept", PermissionCriterion.crt, PermissionOperation.edit, PermissionResource.dept);
        assertRule("stp:view:airp", PermissionCriterion.stp, PermissionOperation.view, PermissionResource.airp);
        assertRule("mng:edit:team", PermissionCriterion.mng, PermissionOperation.edit, PermissionResource.team);
        assertRule("mng:view:goal", PermissionCriterion.mng, PermissionOperation.view, PermissionResource.goal);
        assertEquals(400, statusOf(() -> permissions.configure(
                Role.ADMIN, "mng:view:jrpc")));
    }

    @Test
    @DisplayName("审计后缀可解析：mng:view:audt 仍只用于只读审计查看")
    void auditSuffixRemainsReadOnly() {
        PermissionRule rule = PermissionRule.parse("mng:view:audt");
        assertEquals(PermissionResource.audt, rule.resource());
        assertEquals(PermissionOperation.view, rule.operation());
        assertEquals(PermissionCriterion.mng,
                permissions.criterion(Role.ADMIN, PermissionOperation.view, PermissionResource.audt));
        assertEquals(PermissionCriterion.stp,
                permissions.criterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.audt));
        // audt 只有 view 行，不存在 edit 业务行。
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from role_permission where resource_name='audt' "
                        + "and operation_name='edit' and disabled=false", Integer.class));
    }

    @Test
    @DisplayName("五职位矩阵与组织层级隔离：cust/memb 精确增量且上级/管理员不继承客户关联")
    void fivePositionMatrixAndOrganizationIsolation() {
        // 既有 75 格未被覆盖，V53 新增 8 格。
        assertEquals(75, jdbc.queryForObject(
                "select count(*) from role_permission where disabled=false "
                        + "and resource_name not in ('cust','memb')", Integer.class));
        assertEquals(8, jdbc.queryForObject(
                "select count(*) from role_permission where disabled=false "
                        + "and resource_name in ('cust','memb')", Integer.class));

        assertCell(Role.FOUNDER, PermissionResource.cust, "mng", "mng");
        assertCell(Role.ADMIN, PermissionResource.cust, "slf", "stp");
        assertCell(Role.DEPARTMENT_HEAD, PermissionResource.cust, "slf", "stp");
        assertCell(Role.TEAM_LEAD, PermissionResource.cust, "slf", "stp");
        assertCell(Role.EMPLOYEE, PermissionResource.cust, "slf", "stp");

        assertCell(Role.FOUNDER, PermissionResource.memb, "mng", "mng");
        assertCell(Role.ADMIN, PermissionResource.memb, "stp", "stp");
        assertCell(Role.DEPARTMENT_HEAD, PermissionResource.memb, "stp", "stp");
        assertCell(Role.TEAM_LEAD, PermissionResource.memb, "stp", "stp");
        assertCell(Role.EMPLOYEE, PermissionResource.memb, "stp", "stp");

        PermissionEvaluator.UserFact employee =
                new PermissionEvaluator.UserFact(830000101L, Role.EMPLOYEE);
        PermissionEvaluator.ResourceFacts ownCustomer =
                new PermissionEvaluator.ResourceFacts(employee, List.of(employee));
        PermissionCriterion custView = permissions.criterion(
                Role.EMPLOYEE, PermissionOperation.view, PermissionResource.cust);
        assertTrue(PermissionEvaluator.allows(employee, custView, ownCustomer));

        // 同级/上级、管理员、审核身份即使能看到同一个人，也不因此获得该客户。
        PermissionEvaluator.UserFact departmentHead =
                new PermissionEvaluator.UserFact(830000102L, Role.DEPARTMENT_HEAD);
        PermissionEvaluator.UserFact teamLead =
                new PermissionEvaluator.UserFact(830000103L, Role.TEAM_LEAD);
        PermissionEvaluator.UserFact admin =
                new PermissionEvaluator.UserFact(830000104L, Role.ADMIN);
        PermissionEvaluator.UserFact reviewer =
                new PermissionEvaluator.UserFact(830000105L, Role.DEPARTMENT_HEAD);
        for (PermissionEvaluator.UserFact outsider : List.of(departmentHead, teamLead, admin, reviewer)) {
            assertFalse(PermissionEvaluator.allows(outsider, custView, ownCustomer),
                    outsider.role() + " 不得继承员工的客户关联");
        }

        // 创始人 mng 在无关联时仍可全量查看；普通人的 slf 不能靠组织层级扩展。
        PermissionEvaluator.UserFact founder =
                new PermissionEvaluator.UserFact(830000106L, Role.FOUNDER);
        assertTrue(PermissionEvaluator.allows(founder,
                permissions.criterion(Role.FOUNDER, PermissionOperation.view, PermissionResource.cust),
                new PermissionEvaluator.ResourceFacts(founder, List.of())));
    }

    private void assertCell(Role role, PermissionResource resource, String view, String edit) {
        assertEquals(PermissionCriterion.valueOf(view),
                permissions.criterion(role, PermissionOperation.view, resource),
                role + ":view:" + resource);
        assertEquals(PermissionCriterion.valueOf(edit),
                permissions.criterion(role, PermissionOperation.edit, resource),
                role + ":edit:" + resource);
    }

    private static void assertRule(String name, PermissionCriterion criterion,
                                   PermissionOperation operation, PermissionResource resource) {
        PermissionRule rule = PermissionRule.parse(name);
        assertEquals(criterion, rule.criterion(), name);
        assertEquals(operation, rule.operation(), name);
        assertEquals(resource, rule.resource(), name);
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (com.pandora.server.services.shared.BusinessException ex) {
            return ex.status();
        }
    }
}