package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

/** 失败审计必须在原业务事务回滚后独立落库，且不伪造业务目标。 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerAuditFailureMysqlTest {

    @Autowired
    CustomerService customers;
    @Autowired
    ModuleTestConfiguration.TestUsers users;
    @Autowired
    PlatformTransactionManager transactions;
    @Autowired
    JdbcTemplate jdbc;

    @Test
    @DisplayName("非创始人创建失败在原事务回滚后写失败审计")
    void failedCreateIsAuditedAfterRollback() {
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        String name = "失败审计客户-" + employee.id();
        assertThrows(BusinessException.class, () -> new TransactionTemplate(transactions)
                .execute(status -> {
                    customers.create(employee, new CustomerDtos.CreateRequest(
                            name, "ENTERPRISE", "敏感联系人", "13900000001",
                            "敏感地址", "敏感备注"));
                    return null;
                }));

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer where name=?", Integer.class, name));
        Map<String, Object> row = jdbc.queryForMap(
                "select success,error_code,target_type,target_id,after_json "
                        + "from business_audit_log where action_code='CUSTOMER_CREATE' "
                        + "and actor_user_id=? order by id desc limit 1", employee.id());
        assertFalse((Boolean) row.get("success"));
        assertEquals("FORBIDDEN", row.get("error_code"));
        assertEquals("CUSTOMER", row.get("target_type"));
        assertNull(row.get("target_id"));
        assertNull(row.get("after_json"));
    }
}