package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.SqlCaptureStatementInspector;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Locale;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 授权名单姓名投影必须一次分页查询带出，不随人数逐条读取 app_user。
 */
@SpringBootTest(properties =
        "spring.jpa.properties.hibernate.session_factory.statement_inspector="
                + "com.pandora.server.tests.shared.SqlCaptureStatementInspector")
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerUserQueryCountTest {

    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;

    @Test
    @DisplayName("姓名投影一次查询不随人数线性增长")
    void nameProjectionUsesTwoCustomerUserQueriesRegardlessOfRowCount() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "姓名投影客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        List<PermissionEvaluator.UserFact> targets = java.util.stream.IntStream.range(0, 8)
                .mapToObj(index -> users.create(Role.EMPLOYEE)).toList();
        for (PermissionEvaluator.UserFact target : targets) {
            customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    target.id(), false, false, false, true, null));
        }

        SqlCaptureStatementInspector.clear();
        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20);

        List<String> customerUserQueries = SqlCaptureStatementInspector.statements().stream()
                .map(sql -> sql.toLowerCase(Locale.ROOT))
                .filter(sql -> sql.contains("from customer_user"))
                .toList();
        assertEquals(2, customerUserQueries.size(),
                "分页与 count 应共两次 customer_user 查询，实际：" + customerUserQueries);
        assertTrue(customerUserQueries.get(0).contains("left join app_user")
                        || customerUserQueries.get(1).contains("left join app_user"),
                "分页查询必须一次 join app_user 取姓名，不得逐条查询：" + customerUserQueries);
        assertEquals(targets.size(), page.total());
        assertEquals(targets.size(), page.items().size());
        for (int i = 0; i < targets.size(); i++) {
            assertEquals("测试用户" + targets.get(i).id(), page.items().get(i).name());
        }
    }

    @Test
    @DisplayName("有效名单批量姓名与访问边界")
    void activeListUsesBatchJoinAcrossUsersAndRejectsNonFounders() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact activeUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact disabledUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact outsider = users.create(Role.EMPLOYEE);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "有效名单投影客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        for (PermissionEvaluator.UserFact target : List.of(activeUser, disabledUser)) {
            customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    target.id(), false, false, false, true, null));
        }
        // 停用用户：账号行停用但有效关系仍在，名单必须保留其姓名。
        jdbc.update("update app_user set status='DISABLED' where user_id=?", disabledUser.id());
        // 缺失引用：关系行指向已不存在的 app_user 行（历史脏数据），left join 姓名为空。
        long orphanUserId = 9_000_000_000L + customerId;
        jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
        jdbc.update("insert into customer_user(customer_id,user_id,granted_by) values(?,?,?)",
                customerId, orphanUserId, founder.id());
        jdbc.execute("SET FOREIGN_KEY_CHECKS=1");

        SqlCaptureStatementInspector.clear();
        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20);

        List<String> customerUserQueries = SqlCaptureStatementInspector.statements().stream()
                .map(sql -> sql.toLowerCase(Locale.ROOT))
                .filter(sql -> sql.contains("from customer_user"))
                .toList();
        assertEquals(2, customerUserQueries.size(),
                "名单分页与 count 应共两次 customer_user 查询，实际：" + customerUserQueries);
        assertTrue(customerUserQueries.get(0).contains("left join app_user")
                        || customerUserQueries.get(1).contains("left join app_user"),
                "名单分页必须一次 join app_user 取姓名，不得逐条查询：" + customerUserQueries);
        assertEquals(3, page.total());
        assertEquals(3, page.items().size());
        for (CustomerDtos.CustomerUserView item : page.items()) {
            if (item.userId() == orphanUserId) {
                assertNull(item.name(), "缺失引用的行姓名为空但不抛错");
            } else {
                assertEquals("测试用户" + item.userId(), item.name(),
                        "停用用户的姓名必须随批量投影保留");
            }
        }

        // 普通员工不得借名单接口列举他人授权。
        assertEquals(403, statusOf(() ->
                customerUsers.page(outsider, customerId, 0, 20)));
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (BusinessException ex) {
            return ex.status();
        }
    }
}
