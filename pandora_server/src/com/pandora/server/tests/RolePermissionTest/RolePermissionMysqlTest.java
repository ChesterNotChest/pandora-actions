package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.schema.*;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 必须指向隔离 MySQL；Flyway 与 Hibernate validate 同时执行。 */
@SpringBootTest
@org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
public class RolePermissionMysqlTest {
    @Autowired PermissionService permissions;
    @Autowired JdbcTemplate jdbc;
    @Autowired org.springframework.test.web.servlet.MockMvc mvc;

    @Test void employeeWebAdmissionDoesNotGrantCompanyGoalWrites() {
        var employee = new com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact(1, Role.EMPLOYEE);
        var failure = assertThrows(BusinessException.class, () -> permissions.require(employee,
                PermissionOperation.edit, PermissionResource.goal,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(employee)));
        assertEquals(403, failure.status());
    }

    @Test
    void defaultIdentityAdapterRejectsProtectedHttpEvenWithClaimedIdentity() throws Exception {
        for (String path : new String[]{"/api/goals", "/api/journals/1"}) {
            mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get(path)
                    .header("Authorization","Bearer ADMIN").header("X-Role","ADMIN").header("X-User-Id","1"))
                    .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isUnauthorized())
                    .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath("$.error.code").value("UNAUTHENTICATED"));
        }
    }

    @Test
    void authoritativeMatrixHasExactlyNinetyThreeActiveCellsAndReadOnlyAuditResource() {
        String[] resources = {"task", "jrnl", "user", "dept", "airp", "team", "goal", "audt", "cust", "memb", "ectr"};
        String[][] expected = {
                {"hie slf", "mng mng", "mng mng", "mng mng", "mng stp", "mng mng", "mng mng", "mng stp",
                        "slf stp", "stp stp", "mng mng"},
                {"hie slf", "hie slf", "mng slf", "mng mng", "hie stp", "mng mng", "mng mng", "stp stp",
                        "mng mng", "mng mng", "stp stp"},
                {"hie slf", "hie slf", "mng slf", "mng crt", "slf stp", "mng mng", "mng stp", "stp stp",
                        "slf stp", "stp stp", "stp stp"},
                {"hie slf", "hie slf", "mng slf", "mng stp", "slf stp", "mng crt", "mng stp", "stp stp",
                        "slf stp", "stp stp", "stp stp"},
                {"hie slf", "hie slf", "mng slf", "mng stp", "slf stp", "mng stp", "mng stp", "stp stp",
                        "slf stp", "stp stp", "stp stp"}
        };
        // 既有 75 格保持不变；cust/memb 8 格，V59 再新增 ectr 五职位 view/edit 共 10 格。
        assertEquals(93, jdbc.queryForObject("select count(*) from role_permission where disabled = false", Integer.class));
        assertEquals("mng:view:user", jdbc.queryForObject(
                "select permission_entity_name from role_permission where role_name='ADMIN' "
                        + "and operation_name='view' and resource_name='user' and disabled=false", String.class));
        for (Role role : Role.values()) {
            for (int i = 0; i < resources.length; i++) {
                String[] pair = expected[role.ordinal()][i].split(" ");
                for (PermissionOperation operation : PermissionOperation.values()) {
                    assertEquals(PermissionCriterion.valueOf(pair[operation.ordinal()]),
                            permissions.criterion(role, operation, PermissionResource.valueOf(resources[i])),
                            role + ":" + operation + ":" + resources[i]);
                }
            }
        }
    }

    @Test
    void repeatedConfigurationIsIdempotentAndConflictingCriterionCannotOverwrite() {
        Long id = jdbc.queryForObject("select id from role_permission where role_name='ADMIN' "
                + "and operation_name='view' and resource_name='goal'", Long.class);
        permissions.configure(Role.ADMIN, "mng:view:goal");
        permissions.configure(Role.ADMIN, "mng:view:goal");
        BusinessException conflict = assertThrows(BusinessException.class,
                () -> permissions.configure(Role.ADMIN, "stp:view:goal"));
        assertEquals(409, conflict.status());
        assertEquals("STATE_CONFLICT", conflict.code());
        assertEquals(id, jdbc.queryForObject("select id from role_permission where role_name='ADMIN' "
                + "and operation_name='view' and resource_name='goal'", Long.class));
        assertEquals("mng:view:goal", jdbc.queryForObject("select permission_entity_name from role_permission "
                + "where id=?", String.class, id));
    }

    @Test
    void legacyResourceRemainsStoredButCannotBeConfiguredOrEvaluated() {
        jdbc.update("insert into role_permission(role_name,permission_entity_name,operation_name,resource_name,disabled) "
                + "values ('ADMIN','mng:view:jrpc','view','jrpc',true)");
        BusinessException invalid = assertThrows(BusinessException.class,
                () -> permissions.configure(Role.ADMIN, "mng:view:jrpc"));
        assertEquals(400, invalid.status());
        assertThrows(IllegalArgumentException.class, () -> PermissionResource.valueOf("jrpc"));
        assertEquals(1, jdbc.queryForObject("select count(*) from role_permission where resource_name='jrpc' "
                + "and disabled=true", Integer.class));
    }
}
