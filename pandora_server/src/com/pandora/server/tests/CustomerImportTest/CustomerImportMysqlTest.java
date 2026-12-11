package com.pandora.server.tests.CustomerImportTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.CustomerImportDtos.*;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerImportService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = "spring.config.import=")
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class CustomerImportMysqlTest {
    @Autowired CustomerImportService imports;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    private final String prefix = "import-" + UUID.randomUUID() + "-";
    private static final long ORDER = 1790814600000L;

    @Test
    void 创建更新跳过摘要() {
        var founder = users.create(Role.FOUNDER);
        String retained = prefix + "Retain";
        customers.create(founder, new CustomerDtos.CreateRequest(
                retained, "ENTERPRISE", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2027, 1, 1), "100.00", 3, 1));
        var update = row(3, retained, "2028-01-01", "123.45", ORDER);
        var create = row(2, prefix + "New", null, "15.00", ORDER);
        var preview = imports.preview(founder, new CustomerImportRequest(List.of(create, update)));
        assertEquals(List.of(ImportStatus.CREATE, ImportStatus.UPDATE),
                preview.rows().stream().map(CustomerImportPreviewRow::status).toList());
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name = ?",
                Integer.class, create.customer().name));
        assertEquals(0, audits(founder, true));
        var first = submit(founder, create, update);
        assertEquals(1, first.created());
        assertEquals(1, first.updated());
        assertEquals(0, first.skipped());
        var data = customers.get(founder, matches(founder, update).matchedCustomerId());
        assertEquals("123.45", data.get("benefitsReturnedAmount"));
        assertEquals("原备注", data.get("notes"));
        assertEquals("原地址", data.get("address"));
        assertEquals(CustomerType.ENTERPRISE, data.get("customerType"));
        assertEquals(ORDER, data.get("sourceOrderAt"));
        var repeat = submit(founder, create, update);
        assertEquals(2, repeat.skipped());
        assertEquals(List.of("UNCHANGED", "UNCHANGED"),
                repeat.skippedRows().stream().map(CustomerImportSkippedRow::reason).toList());
        assertEquals(2, audits(founder, true));
        var snapshots = jdbc.queryForList("""
                select after_json from business_audit_log where actor_user_id = ?
                and action_code = 'CUSTOMER_IMPORT' and target_type = 'CUSTOMER'
                and target_id is null and success = true order by id
                """, String.class, founder.id());
        assertEquals(2, snapshots.size());
        for (String snapshot : snapshots) {
            assertTrue(snapshot.contains("\"created\""));
            assertTrue(snapshot.contains("\"updated\""));
            assertTrue(snapshot.contains("\"skipped\""));
            assertFalse(snapshot.contains(prefix));
            assertFalse(snapshot.contains("13800138000"));
        }
    }

    @Test
    void 任一行失败整单回滚() {
        var founder = users.create(Role.FOUNDER);
        String conflict = prefix + "Z";
        var existing = row(3, conflict, "2030-01-01", "20.00", ORDER);
        submit(founder, existing);
        var incoming = row(2, prefix + "A", null, "19.00", ORDER);
        var differentAmount = row(3, conflict, "2030-01-01", "21.00", ORDER);
        var match = matches(founder, existing);
        var sameKeyDifferentAmount = new CustomerImportRow(3, ORDER,
                differentAmount.customer(), match.matchedCustomerId(), match.existing().updatedAt());
        var exception = assertThrows(BusinessException.class,
                () -> imports.commit(founder, new CustomerImportRequest(List.of(incoming, sameKeyDifferentAmount))));
        assertEquals(400, exception.status());
        assertTrue(exception.fields().containsKey("rows.3.name"));
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name = ?",
                Integer.class, incoming.customer().name));
        assertEquals(1, audits(founder, true));
        assertEquals(1, audits(founder, false));
    }

    @Test
    void 同名歧义与二进制精确比较() {
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "Exact";
        for (int i = 0; i < 2; i++) {
            customers.create(founder, new CustomerDtos.CreateRequest(name, "ORDINARY", null, null, null, null));
        }
        assertEquals(ImportStatus.CONFLICT, matches(founder, row(2, " " + name + " ", null, "20", ORDER)).status());
        assertEquals(ImportStatus.CREATE, matches(founder,
                row(2, prefix + "exact", null, "20", ORDER)).status());
        assertEquals(0, audits(founder, true));
    }

    @Test
    void existingTypeAndNotesApplyOnlyWhenEdited() {
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "Notes";
        var first = row(2, name, "2028-01-01", "12", ORDER);
        first.customer().setNotes("保留备注");
        submit(founder, first);
        var changed = row(2, name, "2029-01-01", "13", ORDER);
        changed.customer().customerType = CustomerType.ENTERPRISE;
        changed.customer().setNotes(null);
        submit(founder, changed);
        var current = matches(founder, changed);
        assertEquals(CustomerType.ENTERPRISE, current.existing().customerType());
        assertNull(current.existing().notes());
        assertEquals(ImportStatus.SKIP, matches(founder,
                row(2, name, null, "200", ORDER + 2000)).status());
    }

    @Test
    void 到期日优先且整行更新() {
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "Expiry";
        submit(founder, row(2, name, "2028-01-01", "10.00", ORDER));
        // 库内较晚到期日胜过更晚下单时间：文件行到期日更早 → 跳过
        assertEquals(ImportStatus.SKIP, matches(founder,
                row(3, name, "2027-01-01", "20.00", ORDER + 60_000L)).status());
        // 到期日相同才比下单时间：更晚下单时间胜出并整行更新
        var newer = row(3, name, "2028-01-01", "30.00", ORDER + 60_000L);
        var preview = matches(founder, newer);
        assertEquals(ImportStatus.UPDATE, preview.status());
        var result = submit(founder, newer);
        assertEquals(1, result.updated());
        assertEquals(0, result.created());
        var data = customers.get(founder, preview.matchedCustomerId());
        assertEquals("30.00", data.get("benefitsReturnedAmount"));
        assertEquals(ORDER + 60_000L, data.get("sourceOrderAt"));
    }

    @Test
    void 空日期排序与同键冲突() {
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "NullDate";
        var stored = customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ORDINARY", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2028, 1, 1), "10.00", 8, 2));
        long storedId = ((Number) stored.get("id")).longValue();
        // 空到期日排在有效日期前：文件行空到期日比库内 2028-01-01 更旧 → 跳过
        assertEquals(ImportStatus.SKIP, matches(founder,
                row(3, name, null, "20.00", ORDER)).status());
        // null sourceOrderAt 排在有效时间前：库内 null 比文件行有效时间更旧 → 更新
        var newer = row(3, name, "2028-01-01", "30.00", ORDER);
        var preview = matches(founder, newer);
        assertEquals(ImportStatus.UPDATE, preview.status());
        assertEquals(1, submit(founder, newer).updated());
        assertEquals(ORDER, customers.get(founder, storedId).get("sourceOrderAt"));

        // 同键同内容跳过、同键不同内容逐行冲突且不写入
        String conflict = prefix + "SameKey";
        submit(founder, row(2, conflict, "2028-01-01", "15.00", ORDER));
        assertEquals(ImportStatus.SKIP, matches(founder,
                row(3, conflict, "2028-01-01", "15.00", ORDER)).status());
        assertEquals(ImportStatus.CONFLICT, matches(founder,
                row(3, conflict, "2028-01-01", "16.00", ORDER)).status());

        // 已过期日期仍可读、无自动副作用
        String expired = prefix + "Expired";
        var expiredStored = customers.create(founder, new CustomerDtos.CreateRequest(
                expired, "ORDINARY", null, null, null, null,
                LocalDate.of(2020, 1, 1), "5.00", 0, 0));
        assertEquals(LocalDate.of(2020, 1, 1),
                customers.get(founder, ((Number) expiredStored.get("id")).longValue())
                        .get("membershipExpiresOn"));
    }

    @Test
    void 新客户默认与既有联系方式保留() {
        var founder = users.create(Role.FOUNDER);
        String existingName = prefix + "Keep";
        var stored = customers.create(founder, new CustomerDtos.CreateRequest(
                existingName, "ENTERPRISE", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2027, 1, 1), "100.00", 3, 1));
        long storedId = ((Number) stored.get("id")).longValue();
        // 新客户：普通类型、备注/联系方式/地址为空、正常服务端 ID
        String newName = prefix + "NewDefault";
        submit(founder, row(2, newName, null, "15.00", ORDER));
        long newId = jdbc.queryForObject("select id from customer where name = ?",
                Long.class, newName);
        assertTrue(newId > 0);
        var newData = customers.get(founder, newId);
        assertEquals(CustomerType.ORDINARY, newData.get("customerType"));
        assertNull(newData.get("notes"));
        assertNull(newData.get("address"));
        var newContact = (CustomerDtos.Contact) newData.get("contact");
        assertNull(newContact.contactName());
        assertNull(newContact.contactPhone());
        // 既有客户：未编辑类型/备注时保留联系方式/地址/备注/类型
        var newer = row(3, existingName, "2028-01-01", "120.00", ORDER);
        assertEquals(ImportStatus.UPDATE, matches(founder, newer).status());
        submit(founder, newer);
        var kept = customers.get(founder, storedId);
        var contact = (CustomerDtos.Contact) kept.get("contact");
        assertEquals("联系人", contact.contactName());
        assertEquals("13800138000", contact.contactPhone());
        assertEquals("原地址", kept.get("address"));
        assertEquals("原备注", kept.get("notes"));
        assertEquals(CustomerType.ENTERPRISE, kept.get("customerType"));
    }

    @Test
    void 审计CHECK仅放行导入空目标() {
        // V66：source_order_at 为 DATETIME(3) 且可空
        var column = jdbc.queryForMap("""
                select column_type, is_nullable from information_schema.columns
                where table_schema = database() and table_name = 'customer'
                and column_name = 'source_order_at'
                """);
        assertTrue(((String) column.get("column_type")).toLowerCase().startsWith("datetime(3)"));
        assertEquals("YES", column.get("is_nullable"));
        // AuditAction.CUSTOMER_IMPORT 不要求目标 id
        assertFalse(AuditAction.CUSTOMER_IMPORT.targetRequired());
        // 成功导入写 target_id 为空，CHECK 放行该组合
        var founder = users.create(Role.FOUNDER);
        submit(founder, row(2, prefix + "Check", null, "10.00", ORDER));
        assertEquals(1, jdbc.queryForObject("""
                select count(*) from business_audit_log
                where actor_user_id = ? and action_code = 'CUSTOMER_IMPORT'
                and target_type = 'CUSTOMER' and target_id is null and success = true
                """, Integer.class, founder.id()));
        // 其它 CUSTOMER 成功空 target 仍被 CHECK 拒绝
        var failure = assertThrows(DataAccessException.class, () -> jdbc.update(
                "insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,success,before_json)"
                        + " values(utc_timestamp(3),?,'x','员工','CUSTOMER_UPDATE','CUSTOMER',"
                        + "NULL,true,'{}')",
                founder.id()));
        var sqlFailure = assertInstanceOf(SQLException.class, failure.getMostSpecificCause());
        assertEquals(3819, sqlFailure.getErrorCode());
        assertTrue(sqlFailure.getMessage().contains("ck_business_audit_target_present"));
    }

    private int audits(UserFact actor, boolean success) {
        return jdbc.queryForObject("""
                select count(*) from business_audit_log where actor_user_id = ?
                and action_code = 'CUSTOMER_IMPORT' and target_id is null and success = ?
                """, Integer.class, actor.id(), success);
    }

    private CustomerImportPreviewRow matches(UserFact actor, CustomerImportRow row) {
        return imports.preview(actor, new CustomerImportRequest(List.of(row))).rows().get(0);
    }

    private CustomerImportResult submit(UserFact actor, CustomerImportRow... rows) {
        var request = new CustomerImportRequest(List.of(rows));
        var preview = imports.preview(actor, request);
        var refreshed = new java.util.ArrayList<CustomerImportRow>();
        for (int i = 0; i < rows.length; i++) {
            var row = rows[i];
            var state = preview.rows().get(i);
            refreshed.add(new CustomerImportRow(row.row(), row.sourceOrderAt(), row.customer(),
                    state.matchedCustomerId(), state.existing() == null ? null : state.existing().updatedAt()));
        }
        return imports.commit(actor, new CustomerImportRequest(refreshed));
    }

    private static CustomerImportRow row(int number, String name, String date, String amount, long time) {
        var values = new CustomerImportFields();
        values.name = name;
        values.membershipExpiresOn = date == null ? null : LocalDate.parse(date);
        values.benefitsReturnedAmount = amount;
        values.activityParticipationCount = 8;
        values.noWinCount = 2;
        return new CustomerImportRow(number, time, values, null, null);
    }
}
