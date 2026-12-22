package com.pandora.server.tests.CustomerImportTest;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.CustomerImportDtos.*;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerImportService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataAccessException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.doAnswer;

@SpringBootTest(properties = "spring.config.import=")
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class CustomerImportMysqlTest {
    @Autowired CustomerImportService imports;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManager entityManager;
    @MockitoSpyBean CustomerRepository repository;
    @Autowired ModuleTestConfiguration.TestUsers users;

    // The fixture reuses the sole administrator across tests.
    private long auditStart;

    @BeforeEach
    void captureAuditStart() {
        auditStart = jdbc.queryForObject("select coalesce(max(id), 0) from business_audit_log", Long.class);
    }

    private final String prefix = "import-" + UUID.randomUUID() + "-";
    private static final long ORDER = 1790814600000L;

    @Test
    void 创建更新跳过摘要() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String retained = prefix + "Retain";
        customers.create(founder, new CustomerDtos.CreateRequest(
                retained, "ENTERPRISE", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2027, 1, 1), "100.00", 3, 1));
        var update = row(3, retained, "2028-01-01", "123.45", ORDER);
        var create = row(2, prefix + "New", null, "15.00", ORDER);
        var preview = imports.preview(admin, new CustomerImportRequest(List.of(create, update)));
        assertEquals(List.of(ImportStatus.CREATE, ImportStatus.UPDATE),
                preview.rows().stream().map(CustomerImportPreviewRow::status).toList());
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name = ?",
                Integer.class, create.customer().name));
        assertEquals(0, audits(admin, true));
        var older = row(4, prefix + "Old", null, "8.00", ORDER);
        var stored = customers.create(founder, new CustomerDtos.CreateRequest(
                older.customer().name, "PERSONAL", null, null, null, null,
                LocalDate.of(2029, 1, 1), "50.00", 3, 1));
        var first = submit(admin, create, update, older);
        assertEquals(1, first.created());
        assertEquals(1, first.updated());
        assertEquals(1, first.skipped());
        assertEquals(List.of(new CustomerImportSkippedRow(4, older.customer().name, "OLDER")), first.skippedRows());
        var kept = customers.get(founder, ((Number) stored.get("id")).longValue());
        assertNull(kept.get("sourceOrderAt"));
        assertEquals("50.00", kept.get("benefitsReturnedAmount"));
        var data = customers.get(founder, matches(admin, update).matchedCustomerId());
        assertEquals("123.45", data.get("benefitsReturnedAmount"));
        assertEquals("原备注", data.get("notes"));
        assertEquals("原地址", data.get("address"));
        assertEquals(CustomerType.ENTERPRISE, data.get("customerType"));
        assertEquals(ORDER, data.get("sourceOrderAt"));
        var repeat = submit(admin, create, update);
        assertEquals(2, repeat.skipped());
        assertEquals(List.of("UNCHANGED", "UNCHANGED"),
                repeat.skippedRows().stream().map(CustomerImportSkippedRow::reason).toList());
        assertEquals(2, audits(admin, true));
        var snapshots = jdbc.queryForList("""
                select after_json from business_audit_log where id > ? and actor_user_id = ?
                and action_code = 'CUSTOMER_IMPORT' and target_type = 'CUSTOMER'
                and target_id is null and success = true order by id
                """, String.class, auditStart, admin.id());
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
        var admin = users.create(Role.ADMIN);
        String conflict = prefix + "Z";
        var existing = row(3, conflict, "2030-01-01", "20.00", ORDER);
        submit(admin, existing);
        var incoming = row(2, prefix + "A", null, "19.00", ORDER);
        var differentAmount = row(3, conflict, "2030-01-01", "21.00", ORDER);
        var match = matches(admin, existing);
        var sameKeyDifferentAmount = new CustomerImportRow(3, ORDER,
                differentAmount.customer(), match.matchedCustomerId(), match.existing().updatedAt());
        var exception = assertThrows(BusinessException.class,
                () -> imports.commit(admin, new CustomerImportRequest(List.of(incoming, sameKeyDifferentAmount))));
        assertEquals(400, exception.status());
        assertTrue(exception.fields().containsKey("rows.3.name"));
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name = ?",
                Integer.class, incoming.customer().name));
        assertEquals(1, audits(admin, true));
        assertEquals(1, audits(admin, false));

        var founder = users.create(Role.FOUNDER);
        String changeName = prefix + "B";
        var original = customers.create(founder, new CustomerDtos.CreateRequest(
                changeName, "PERSONAL", null, null, null, null, null, "7.00", 0, 0));
        long id = ((Number) original.get("id")).longValue();
        var change = row(4, changeName, "2030-01-01", "35.00", ORDER);
        var state = matches(admin, change);
        var checked = new CustomerImportRow(4, ORDER, change.customer(), id, state.existing().updatedAt());
        String duplicate = prefix + "ZDuplicate";
        for (int i = 0; i < 2; i++) {
            customers.create(founder, new CustomerDtos.CreateRequest(duplicate, "PERSONAL", null, null, null, null));
        }
        for (var invalid : List.of(row(3, conflict, null, "-1", ORDER),
                row(3, duplicate, null, "12", ORDER), existing, sameKeyDifferentAmount)) {
            var error = assertThrows(BusinessException.class, () -> imports.commit(admin,
                    new CustomerImportRequest(List.of(incoming, checked, invalid))));
            assertEquals(invalid == existing ? 409 : 400, error.status());
            assertEquals("7.00", customers.get(founder, id).get("benefitsReturnedAmount"));
            assertEquals(0, jdbc.queryForObject("select count(*) from customer where name = ?",
                    Integer.class, incoming.customer().name));
        }
    }

    @Test
    void 数据库写入失败回滚已落库的新建和更新() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "B";
        var original = customers.create(founder, new CustomerDtos.CreateRequest(
                name, "PERSONAL", null, null, null, null, null, "7.00", 0, 0));
        long id = ((Number) original.get("id")).longValue();
        var create = row(2, prefix + "A", null, "19.00", ORDER);
        var update = row(3, name, "2030-01-01", "35.00", ORDER);
        var last = row(4, prefix + "Z", null, "1.00", ORDER);

        // 按名称加锁到 Z 时，先验证前两笔已写入当前事务，再让 MySQL 触发真实主键冲突。
        doAnswer(invocation -> {
            entityManager.flush();
            assertEquals(1, jdbc.queryForObject("select count(*) from customer where name = ?",
                    Integer.class, create.customer().name));
            assertEquals(1, jdbc.queryForObject("select count(*) from customer where id = ? and benefits_returned_amount = 35",
                    Integer.class, id));
            jdbc.update("insert into customer(id, name, directory_group, directory_key, customer_type, "
                    + "contact_name, contact_phone, address, notes, membership_expires_on, "
                    + "benefits_returned_amount, activity_participation_count, no_win_count, "
                    + "source_order_at, created_at, updated_at) "
                    + "select id, name, directory_group, directory_key, customer_type, contact_name, "
                    + "contact_phone, address, notes, membership_expires_on, benefits_returned_amount, "
                    + "activity_participation_count, no_win_count, source_order_at, created_at, updated_at "
                    + "from customer where id = ?", id);
            throw new AssertionError("预期 MySQL 拒绝重复主键");
        }).when(repository).lockImportMatches(last.customer().name);

        assertThrows(DuplicateKeyException.class, () -> submit(admin, create, update, last));
        assertEquals(0, jdbc.queryForObject("select count(*) from customer where name in (?, ?)",
                Integer.class, create.customer().name, last.customer().name));
        var kept = customers.get(founder, id);
        assertEquals("7.00", kept.get("benefitsReturnedAmount"));
        assertNull(kept.get("membershipExpiresOn"));
        assertNull(kept.get("sourceOrderAt"));
        assertEquals(0, audits(admin, true));
        assertEquals(1, audits(admin, false));
    }

    @Test
    void 同名歧义与二进制精确比较() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "Exact";
        for (int i = 0; i < 2; i++) {
            customers.create(founder, new CustomerDtos.CreateRequest(name, "PERSONAL", null, null, null, null));
        }
        assertEquals(ImportStatus.CONFLICT, matches(admin, row(2, " " + name + " ", null, "20", ORDER)).status());
        assertEquals(ImportStatus.CREATE, matches(admin,
                row(2, prefix + "exact", null, "20", ORDER)).status());
        assertEquals(ImportStatus.CREATE, matches(admin,
                row(2, prefix + "Éxact", null, "20", ORDER)).status());
        assertEquals(0, audits(admin, true));
    }

    @Test
    void existingTypeAndNotesApplyOnlyWhenEdited() {
        var admin = users.create(Role.ADMIN);
        String name = prefix + "Notes";
        var first = row(2, name, "2028-01-01", "12", ORDER);
        first.customer().setNotes("保留备注");
        submit(admin, first);
        var changed = row(2, name, "2029-01-01", "13", ORDER);
        changed.customer().customerType = CustomerType.ENTERPRISE;
        changed.customer().setNotes(null);
        submit(admin, changed);
        var current = matches(admin, changed);
        assertEquals(CustomerType.ENTERPRISE, current.existing().customerType());
        assertNull(current.existing().notes());
        assertEquals(ImportStatus.SKIP, matches(admin,
                row(2, name, null, "200", ORDER + 2000)).status());
    }

    @Test
    void 到期日优先且整行更新() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "Expiry";
        submit(admin, row(2, name, "2028-01-01", "10.00", ORDER));
        // 库内较晚到期日胜过更晚下单时间：文件行到期日更早 → 跳过
        assertEquals(ImportStatus.SKIP, matches(admin,
                row(3, name, "2027-01-01", "20.00", ORDER + 60_000L)).status());
        // 到期日相同才比下单时间：更晚下单时间胜出并整行更新
        var newer = row(3, name, "2028-01-01", "30.00", ORDER + 60_000L);
        var preview = matches(admin, newer);
        assertEquals(ImportStatus.UPDATE, preview.status());
        var result = submit(admin, newer);
        assertEquals(1, result.updated());
        assertEquals(0, result.created());
        var data = customers.get(founder, preview.matchedCustomerId());
        assertEquals("30.00", data.get("benefitsReturnedAmount"));
        assertEquals(ORDER + 60_000L, data.get("sourceOrderAt"));
    }

    @Test
    void 空日期排序与同键冲突() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String name = prefix + "NullDate";
        var stored = customers.create(founder, new CustomerDtos.CreateRequest(
                name, "PERSONAL", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2028, 1, 1), "10.00", 8, 2));
        long storedId = ((Number) stored.get("id")).longValue();
        // 空到期日排在有效日期前：文件行空到期日比库内 2028-01-01 更旧 → 跳过
        assertEquals(ImportStatus.SKIP, matches(admin,
                row(3, name, null, "20.00", ORDER)).status());
        // null sourceOrderAt 排在有效时间前：库内 null 比文件行有效时间更旧 → 更新
        var newer = row(3, name, "2028-01-01", "30.00", ORDER);
        var preview = matches(admin, newer);
        assertEquals(ImportStatus.UPDATE, preview.status());
        assertEquals(1, submit(admin, newer).updated());
        assertEquals(ORDER, customers.get(founder, storedId).get("sourceOrderAt"));

        // 同键同内容跳过、同键不同内容逐行冲突且不写入
        String conflict = prefix + "SameKey";
        submit(admin, row(2, conflict, "2028-01-01", "15.00", ORDER));
        assertEquals(ImportStatus.SKIP, matches(admin,
                row(3, conflict, "2028-01-01", "15.00", ORDER)).status());
        assertEquals(ImportStatus.CONFLICT, matches(admin,
                row(3, conflict, "2028-01-01", "16.00", ORDER)).status());

        // 已过期日期仍可读、无自动副作用
        String expired = prefix + "Expired";
        var expiredStored = customers.create(founder, new CustomerDtos.CreateRequest(
                expired, "PERSONAL", null, null, null, null,
                LocalDate.of(2020, 1, 1), "5.00", 0, 0));
        assertEquals(LocalDate.of(2020, 1, 1),
                customers.get(founder, ((Number) expiredStored.get("id")).longValue())
                        .get("membershipExpiresOn"));
    }

    @Test
    void 新客户默认与既有联系方式保留() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String existingName = prefix + "Keep";
        var stored = customers.create(founder, new CustomerDtos.CreateRequest(
                existingName, "ENTERPRISE", "联系人", "13800138000", "原地址", "原备注",
                LocalDate.of(2027, 1, 1), "100.00", 3, 1));
        long storedId = ((Number) stored.get("id")).longValue();
        // 新客户：普通类型、备注/联系方式/地址为空、正常服务端 ID
        String newName = prefix + "NewDefault";
        submit(admin, row(2, newName, null, "15.00", ORDER));
        long newId = jdbc.queryForObject("select id from customer where name = ?",
                Long.class, newName);
        assertTrue(newId > 0);
        var newData = customers.get(founder, newId);
        assertEquals(CustomerType.PERSONAL, newData.get("customerType"));
        assertNull(newData.get("notes"));
        assertNull(newData.get("address"));
        var newContact = (CustomerDtos.Contact) newData.get("contact");
        assertNull(newContact.contactName());
        assertNull(newContact.contactPhone());
        // 既有客户：未编辑类型/备注时保留联系方式/地址/备注/类型
        var newer = row(3, existingName, "2028-01-01", "120.00", ORDER);
        assertEquals(ImportStatus.UPDATE, matches(admin, newer).status());
        submit(admin, newer);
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
        var admin = users.create(Role.ADMIN);
        submit(admin, row(2, prefix + "Check", null, "10.00", ORDER));
        assertEquals(1, jdbc.queryForObject("""
                select count(*) from business_audit_log
                where id > ? and actor_user_id = ? and action_code = 'CUSTOMER_IMPORT'
                and target_type = 'CUSTOMER' and target_id is null and success = true
                """, Integer.class, auditStart, admin.id()));
        // 其它 CUSTOMER 成功空 target 仍被 CHECK 拒绝
        var failure = assertThrows(DataAccessException.class, () -> jdbc.update(
                "insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,success,before_json)"
                        + " values(utc_timestamp(3),?,'x','员工','CUSTOMER_UPDATE','CUSTOMER',"
                        + "NULL,true,'{}')",
                admin.id()));
        var sqlFailure = assertInstanceOf(SQLException.class, failure.getMostSpecificCause());
        assertEquals(3819, sqlFailure.getErrorCode());
        assertTrue(sqlFailure.getMessage().contains("ck_business_audit_target_present"));
    }


    @Test
    void indexesImportedCustomerNames() {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String aliceName = "阿" + prefix + "alice";
        String zhangName = "张" + prefix + "三";
        submit(admin, row(2, aliceName, null, "10.00", ORDER),
                row(3, zhangName, null, "12.00", ORDER));
        for (String name : List.of(aliceName, zhangName)) {
            long id = jdbc.queryForObject(
                    "select id from customer where name = ?", Long.class, name);
            CustomerDirectoryKeys.Key expected = CustomerDirectoryKeys.of(name);
            Map<String, Object> stored = jdbc.queryForMap(
                    "select directory_group,directory_key,directory_name_bytes "
                            + "from customer where id = ?", id);
            assertEquals(expected.group(), ((Number) stored.get("directory_group")).intValue());
            assertTrue(java.util.Arrays.equals(expected.key(), (byte[]) stored.get("directory_key")));
            assertTrue(java.util.Arrays.equals(
                    expected.nameBytes(), (byte[]) stored.get("directory_name_bytes")));
            var view = customers.directory(founder, name, 0, 20);
            assertEquals(1, view.result().total());
            assertEquals(id, view.result().items().get(0).getId());
            assertEquals(expected.group() == CustomerDirectoryKeys.HASH_GROUP ? "#"
                            : String.valueOf((char) ('A' + expected.group())),
                    view.sections().get(0).key());
        }
    }

    private int audits(UserFact actor, boolean success) {
        return jdbc.queryForObject("""
                select count(*) from business_audit_log where id > ? and actor_user_id = ?
                and action_code = 'CUSTOMER_IMPORT' and target_id is null and success = ?
                """, Integer.class, auditStart, actor.id(), success);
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
