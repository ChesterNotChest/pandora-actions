package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

/**
 * 劳动合同事实、区间互斥、停用与默认合同的真实数据库回归。
 *
 * <p>附件上传由打桩的 {@link EmployeeContractAttachments} 代替，不触达 OSS；
 * 真实 PDF 与对象读写由 EmployeeContractOssTest 覆盖。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class EmployeeContractMysqlTest {

    @Autowired
    EmployeeContractService contracts;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @MockitoBean
    EmployeeContractAttachments attachments;
    @MockitoBean
    AdminAuditRecorder audit;

    private void stubUpload(String key) {
        when(attachments.verify(anyString(), anyLong(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
    }


    private void stubUploadsByReceipt() {
        when(attachments.verify(anyString(), anyLong(), anyLong())).thenAnswer(invocation ->
                new EmployeeContractAttachments.Uploaded(
                        "emp-key-" + invocation.getArgument(0), 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
    }

    private EmployeeContractDtos.CreateRequest fixed(String no, String start, String end,
                                                     String receipt) {
        return new EmployeeContractDtos.CreateRequest(no, "FIXED",
                LocalDate.parse(start), LocalDate.parse(start),
                end == null ? null : LocalDate.parse(end), receipt);
    }

    @Test
    @DisplayName("固定与无固定期限入库")
    void fixedAndIndefinite() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-fixed");
        contracts.create(admin, userId, fixed("HT-1", "2026-01-01", "2026-12-31", "r1"));
        stubUpload("emp-key-indefinite");
        contracts.create(admin, userId, new EmployeeContractDtos.CreateRequest(
                "HT-2", "INDEFINITE", LocalDate.parse("2026-01-01"), LocalDate.parse("2027-01-01"), null, "r2"));

        assertTrue(jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='employee_contract' and column_name in "
                        + "('status','active','days_remaining')", Integer.class) == 0);
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=? and ends_on is null",
                Integer.class, userId));
    }

    @Test
    @DisplayName("非法字段整单拒绝")
    void invalidFieldsRejected() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-bad");

        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("", "2026-01-01", "2026-12-31", "r")));
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("A".repeat(65), "2026-01-01", "2026-12-31", "r")));
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("HT-3", "2026-12-31", "2026-01-01", "r")));
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                new EmployeeContractDtos.CreateRequest("HT-4", "INDEFINITE", LocalDate.parse("2026-01-01"),
                        LocalDate.parse("2026-01-01"), LocalDate.of(2027, 1, 1), "r")));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
    }

    @Test
    @DisplayName("停用末态与历史保留")
    void disableIsFinal() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-disable");
        EmployeeContractDtos.Item created = contracts.create(admin, userId,
                fixed("HT-5", "2026-01-01", "2026-12-31", "r"));

        contracts.disable(admin, userId, created.contractId());
        Timestamp first = jdbc.queryForObject(
                "select disabled_at from employee_contract where contract_id=?",
                Timestamp.class, created.contractId());
        assertNotNull(first);
        contracts.disable(admin, userId, created.contractId());
        Timestamp second = jdbc.queryForObject(
                "select disabled_at from employee_contract where contract_id=?",
                Timestamp.class, created.contractId());
        assertEquals(first, second);
        assertEquals("DISABLED", contracts.detail(admin, userId, created.contractId()).status());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where contract_id=?", Integer.class,
                created.contractId()));
    }

    @Test
    @DisplayName("相交相邻与不同员工")
    void overlapRules() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-a");
        contracts.create(admin, userId, fixed("A", "2026-01-01", "2026-06-30", "r"));

        stubUpload("emp-key-b");
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("B", "2026-06-30", "2026-12-31", "r")));
        stubUpload("emp-key-c");
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("C", "2025-12-31", "2026-01-01", "r")));
        stubUpload("emp-key-d");
        contracts.create(admin, userId, fixed("D", "2026-07-01", "2026-12-31", "r"));

        UserFact other = users.create(Role.EMPLOYEE);
        stubUpload("emp-key-e");
        contracts.create(admin, other.id(), fixed("E", "2026-01-01", "2026-06-30", "r"));
    }

    @Test
    @DisplayName("停用释放与无期限")
    void disableReleasesPeriod() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-release");
        EmployeeContractDtos.Item first = contracts.create(admin, userId,
                new EmployeeContractDtos.CreateRequest("U1", "INDEFINITE", LocalDate.parse("2026-01-01"),
                        LocalDate.parse("2026-01-01"), null, "r"));
        stubUpload("emp-key-overlap");
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("U2", "2027-01-01", "2027-12-31", "r")));

        contracts.disable(admin, userId, first.contractId());
        stubUpload("emp-key-after");
        contracts.create(admin, userId, fixed("U3", "2027-01-01", "2027-12-31", "r"));
    }

    @Test
    @DisplayName("默认合同不在历史第一页")
    void defaultContractIsGlobal() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();

        // 先生成并停用 19 份历史（2010—2028，彼此不重叠），再创建覆盖今天、
        // 排序落在最后页的生效合同；构造过程本身不触发期间互斥。
        LocalDate start = LocalDate.of(2010, 1, 1);
        for (int i = 0; i < 19; i++) {
            stubUpload("emp-key-history-" + i);
            EmployeeContractDtos.Item history = contracts.create(admin, userId,
                    fixed("H" + i, start.plusYears(i).toString(),
                            start.plusYears(i).plusMonths(11).toString(), "r"));
            contracts.disable(admin, userId, history.contractId());
        }
        stubUpload("emp-key-active");
        EmployeeContractDtos.Item active = contracts.create(admin, userId,
                fixed("ACTIVE", "2000-01-01", "2099-12-31", "r"));

        EmployeeContractDtos.Page firstPage = contracts.page(admin, userId, 0, 10);
        assertEquals(20, firstPage.total());
        assertEquals(active.contractId(), (long) firstPage.defaultContractId());
        assertTrue(firstPage.items().stream()
                .noneMatch(item -> item.contractId() == active.contractId()));
    }


    @Test
    @DisplayName("响应丢失后的同凭据重试")
    void retrySameReceipt() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-idem");
        EmployeeContractDtos.Item first = contracts.create(admin, userId,
                fixed("IDEM", "2026-01-01", "2026-12-31", "r"));

        EmployeeContractDtos.Item again = contracts.create(admin, userId,
                fixed("IDEM", "2026-01-01", "2026-12-31", "r"));
        assertEquals(first.contractId(), again.contractId());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));

        stubUpload("emp-key-idem");
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("CHANGED", "2026-01-01", "2026-12-31", "r")));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("审计失败时创建回滚")
    void auditFailureRollsBack() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-audit-fail");
        org.mockito.Mockito.doThrow(new IllegalStateException("audit down"))
                .when(audit).record(anyLong(), any(), any(), any(), any(), any(), any(), any());
        assertThrows(IllegalStateException.class, () -> contracts.create(admin, userId,
                fixed("AUDIT", "2026-01-01", "2026-12-31", "r")));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
    }


    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("并发停用与新增")
    void concurrentDisableAndCreate() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUploadsByReceipt();
        EmployeeContractDtos.Item first = contracts.create(admin, userId,
                fixed("A", "2026-01-01", "2026-12-31", "r-a"));

        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        java.util.concurrent.CountDownLatch start = new java.util.concurrent.CountDownLatch(1);
        java.util.concurrent.Future<Boolean> stopping = pool.submit(() -> {
            start.await();
            contracts.disable(admin, userId, first.contractId());
            return true;
        });
        java.util.concurrent.Future<Boolean> adding = pool.submit(() -> {
            start.await();
            try {
                contracts.create(admin, userId, fixed("B", "2026-06-01", "2026-12-31", "r-b"));
                return true;
            } catch (BusinessException conflict) {
                return false;
            }
        });
        start.countDown();
        assertTrue(stopping.get(30, java.util.concurrent.TimeUnit.SECONDS));
        boolean added = adding.get(30, java.util.concurrent.TimeUnit.SECONDS);
        pool.shutdownNow();

        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where contract_id=? and disabled_at is not null",
                Integer.class, first.contractId()));
        long total = jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Long.class, userId);
        assertEquals(added ? 2 : 1, total);
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("并发新增和停用")
    void concurrentCreate() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        java.util.concurrent.CountDownLatch start = new java.util.concurrent.CountDownLatch(1);
        java.util.List<java.util.concurrent.Future<Boolean>> results = new java.util.ArrayList<>();
        for (int i = 0; i < 2; i++) {
            final int index = i;
            results.add(pool.submit(() -> {
                stubUpload("emp-key-concurrent-" + index);
                start.await();
                try {
                    contracts.create(admin, userId, fixed("C" + index, "2026-01-01",
                            "2026-12-31", "r" + index));
                    return true;
                } catch (com.pandora.server.services.shared.BusinessException conflict) {
                    return false;
                }
            }));
        }
        start.countDown();
        int success = 0;
        for (var future : results) {
            if (future.get(30, java.util.concurrent.TimeUnit.SECONDS)) {
                success++;
            }
        }
        pool.shutdownNow();
        assertEquals(1, success);
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=? and disabled_at is null",
                Integer.class, userId));
    }

    @Test
    @DisplayName("提醒只返回本页生效中且 0-30 天")
    void reminders() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-remind");
        LocalDate today = LocalDate.now();
        contracts.create(admin, userId, new EmployeeContractDtos.CreateRequest(
                "R1", "FIXED", today.minusDays(10), today.minusDays(10),
                today.plusDays(30), "r"));
        EmployeeContractDtos.ReminderResponse response =
                contracts.reminders(admin, List.of(userId, userId, 0L, -1L));
        assertEquals(today, response.asOfDate());
        assertEquals(1, response.items().size());
        assertEquals(30, response.items().get(0).daysRemaining());
    }
}
