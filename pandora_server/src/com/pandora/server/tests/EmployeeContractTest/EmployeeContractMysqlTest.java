package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind;
import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractService;
import com.pandora.server.services.UserService;
import com.pandora.server.services.EmployeeContractCleanupService;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import java.time.Clock;
import java.time.Duration;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import jakarta.persistence.EntityManager;
import tools.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 劳动合同事实、区间互斥、停用与默认合同的真实数据库回归。
 *
 * <p>附件上传由打桩的 {@link EmployeeContractAttachments} 代替，不触达 OSS；
 * 真实 PDF 与对象读写由 EmployeeContractHttpTest 覆盖。并发用例各自持独立
 * receipt/对象 Key，最终事实由真实用户行锁串行决定。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class EmployeeContractMysqlTest {

    @Autowired
    UserLifecycleLockPort lifecycleLocks;
    @Autowired
    EmployeeContractService contracts;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    ModuleTestConfiguration.TestUsers users;
    @Autowired
    PlatformTransactionManager transactionManager;
    @Autowired
    BusinessDate businessDate;
    @Autowired
    EntityManager entityManager;
    @Autowired
    UserService userService;
    @Autowired
    ObjectMapper json;

    @MockitoSpyBean
    EmployeeContractRepository contractRepository;
    @MockitoSpyBean
    UserRepository userRepository;
    @MockitoBean
    EmployeeContractAttachments attachments;
    @MockitoBean
    AdminAuditRecorder audit;

    /** 每次测试实例独立，避免非事务并发用例的固定对象 Key 跨轮残留。 */
    private final String uploadScope = UUID.randomUUID().toString();

    @AfterEach
    void cleanupNonTransactionalFixtures() {
        // 类级事务用例由 Spring 回滚；3 个非事务用例留下的行必须用既有测试
        // 身份清理入口释放，否则固定 Key 会在下一次构建再次命中。
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            users.cleanupDatabase();
        }
    }

    private String uploadKey(String receipt, long userId) {
        return "emp-key-" + uploadScope + "-" + userId + "-" + receipt;
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("待入职创建先持上传者锁提交后清理跳过删除")
    void pendingCreateAndCleanupSerializeOnUploaderRowLock() throws Exception {
        var admin = users.create(Role.ADMIN);
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        var storage = Mockito.mock(OssStorage.class);
        when(storage.list("employee-contracts/", null, 10)).thenReturn(new OssStorage.Page(
                List.of(new OssStorage.Entry(key, Instant.now().minus(Duration.ofDays(2)))), null));
        CountDownLatch createEntered = new CountDownLatch(1);
        CountDownLatch releaseCreate = new CountDownLatch(1);
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        doAnswer(invocation -> {
            createEntered.countDown();
            if (!releaseCreate.await(10, TimeUnit.SECONDS)) {
                throw new IllegalStateException("等待创建继续超时");
            }
            return null;
        }).when(attachments).requireObjectMatches(any());
        CountDownLatch cleanupWaiting = new CountDownLatch(1);
        CountDownLatch cleanupAcquired = new CountDownLatch(1);
        UserLifecycleLockPort observed = id -> {
            assertEquals(admin.id(), id);
            cleanupWaiting.countDown();
            lifecycleLocks.lock(id);
            cleanupAcquired.countDown();
        };
        var cleanup = new EmployeeContractCleanupService(storage, attachments, contractRepository,
                userRepository, observed, Clock.systemUTC(), null, transactionManager, Duration.ofHours(1), 10, 1);
        ExecutorService worker = Executors.newFixedThreadPool(2);
        try {
            String username = "pending-create-" + UUID.randomUUID();
            UserDtos.CreateRequest request = onboardingRequest(username, "receipt-" + UUID.randomUUID());
            Future<UserDtos.InitialPasswordDelivered> creation =
                    worker.submit(() -> userService.create(admin, request));
            assertTrue(createEntered.await(10, TimeUnit.SECONDS));
            Future<Integer> cleaning = worker.submit(cleanup::runOnce);
            assertTrue(cleanupWaiting.await(10, TimeUnit.SECONDS));
            assertFalse(cleanupAcquired.await(250, TimeUnit.MILLISECONDS),
                    "清理事务必须等待创建事务持有的上传管理员行锁");
            releaseCreate.countDown();
            UserDtos.InitialPasswordDelivered delivered = creation.get(10, TimeUnit.SECONDS);
            assertEquals(0, cleaning.get(10, TimeUnit.SECONDS));
            assertTrue(cleanupAcquired.await(10, TimeUnit.SECONDS));
            verify(attachments, never()).delete(key);
            assertTrue(contractRepository.existsByAttachmentObjectKey(key));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from employee_contract where user_id=? and attachment_object_key=?",
                    Integer.class, delivered.userId(), key));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from app_user where user_id=?", Integer.class, delivered.userId()));
        } finally {
            releaseCreate.countDown();
            worker.shutdownNow();
        }
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("待入职清理先删对象后创建锁内拒绝且无残留")
    void pendingCleanupThenCreateRejectsWithoutResidue() throws Exception {
        var admin = users.create(Role.ADMIN);
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        var storage = Mockito.mock(OssStorage.class);
        when(storage.list("employee-contracts/", null, 10)).thenReturn(new OssStorage.Page(
                List.of(new OssStorage.Entry(key, Instant.now().minus(Duration.ofDays(2)))), null));
        CountDownLatch deleteEntered = new CountDownLatch(1);
        CountDownLatch releaseDelete = new CountDownLatch(1);
        doAnswer(invocation -> {
            deleteEntered.countDown();
            if (!releaseDelete.await(10, TimeUnit.SECONDS)) {
                throw new IllegalStateException("等待清理继续超时");
            }
            return null;
        }).when(attachments).delete(key);
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        doThrow(BusinessException.invalid("uploadReceipt", "上传对象不存在或已被清理"))
                .when(attachments).requireObjectMatches(any());
        var cleanup = new EmployeeContractCleanupService(storage, attachments, contractRepository,
                userRepository, lifecycleLocks, Clock.systemUTC(), null, transactionManager,
                Duration.ofHours(1), 10, 1);
        ExecutorService worker = Executors.newFixedThreadPool(2);
        try {
            Future<Integer> cleaning = worker.submit(cleanup::runOnce);
            assertTrue(deleteEntered.await(10, TimeUnit.SECONDS));
            String username = "pending-cleaned-" + UUID.randomUUID();
            UserDtos.CreateRequest request = onboardingRequest(username, "receipt-" + UUID.randomUUID());
            Future<UserDtos.InitialPasswordDelivered> creation =
                    worker.submit(() -> userService.create(admin, request));
            assertThrows(java.util.concurrent.TimeoutException.class,
                    () -> creation.get(250, TimeUnit.MILLISECONDS),
                    "创建事务必须等待清理事务持有的上传管理员行锁");
            releaseDelete.countDown();
            assertEquals(1, cleaning.get(10, TimeUnit.SECONDS));
            var failure = assertThrows(java.util.concurrent.ExecutionException.class,
                    () -> creation.get(10, TimeUnit.SECONDS));
            BusinessException rejected = (BusinessException) failure.getCause();
            assertEquals(400, rejected.status());
            assertTrue(rejected.fields().containsKey("contract.uploadReceipt"));
            verify(attachments, times(1)).delete(key);
            assertFalse(contractRepository.existsByAttachmentObjectKey(key));
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from app_user where username=?", Integer.class, username));
        } finally {
            releaseDelete.countDown();
            worker.shutdownNow();
        }
    }

    private void cleanupApiUsers(String... usernames) {
        for (String username : usernames) {
            List<Long> ids = jdbc.queryForList(
                    "select user_id from app_user where username=?", Long.class, username);
            for (Long id : ids) {
                jdbc.update("delete from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' "
                        + "and target_type='EMPLOYEE_CONTRACT' and target_id in "
                        + "(select contract_id from employee_contract where user_id=?)", id);
                jdbc.update("delete from business_audit_log where action_code='USER_CREATE' and target_id=?", id);
                jdbc.update("delete from employee_contract where user_id=?", id);
                jdbc.update("delete from app_user where user_id=?", id);
            }
        }
    }

    private List<AuditAction> auditActions() {
        return Mockito.mockingDetails(audit).getInvocations().stream()
                .filter(call -> call.getMethod().getName().equals("record"))
                .map(call -> call.getArgument(1, AuditAction.class)).toList();
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("首次合同与人员同事务原子提交并写两条成功审计")
    void createAtomicCommitsUserAndFirstContract() throws Exception {
        var admin = users.create(Role.ADMIN);
        String username = "atomic-" + UUID.randomUUID();
        String receipt = "receipt-" + UUID.randomUUID();
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        try {
            var delivered = userService.create(admin, onboardingRequest(username, receipt));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from app_user where user_id=?", Integer.class, delivered.userId()));
            var contract = jdbc.queryForMap(
                    "select * from employee_contract where user_id=?", delivered.userId());
            assertEquals(key, contract.get("attachment_object_key"));
            assertEquals(0, new java.math.BigDecimal("8888.50").compareTo(
                    (java.math.BigDecimal) contract.get("salary")));
            List<AuditAction> actions = auditActions();
            assertTrue(actions.contains(AuditAction.USER_CREATE));
            assertTrue(actions.contains(AuditAction.EMPLOYEE_CONTRACT_CREATE));
            verify(attachments, times(1)).requireObjectMatches(any());
        } finally {
            cleanupApiUsers(username);
            users.cleanupDatabase();
        }
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("对象已清理时整单拒绝且不留人员、合同或成功审计")
    void createAtomicRollbackLeavesNoUserOrContract() throws Exception {
        var admin = users.create(Role.ADMIN);
        String username = "rolled-" + UUID.randomUUID();
        String receipt = "receipt-" + UUID.randomUUID();
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        doThrow(BusinessException.invalid("uploadReceipt", "上传对象不存在或已被清理"))
                .when(attachments).requireObjectMatches(any());
        try {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.create(admin, onboardingRequest(username, receipt)));
            assertEquals(400, ex.status());
            assertTrue(ex.fields().containsKey("contract.uploadReceipt"));
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from app_user where username=?", Integer.class, username));
            assertFalse(contractRepository.existsByAttachmentObjectKey(key));
            assertFalse(auditActions().contains(AuditAction.USER_CREATE));
            assertFalse(auditActions().contains(AuditAction.EMPLOYEE_CONTRACT_CREATE));
        } finally {
            cleanupApiUsers(username);
            users.cleanupDatabase();
        }
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("合同成功审计失败时人员与合同整体回滚")
    void onboardingAuditFailureRollsBackBoth() throws Exception {
        var admin = users.create(Role.ADMIN);
        String username = "audit-fail-" + UUID.randomUUID();
        String receipt = "receipt-" + UUID.randomUUID();
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        doAnswer(invocation -> {
            if (invocation.getArgument(1) == AuditAction.EMPLOYEE_CONTRACT_CREATE) {
                throw new IllegalStateException("audit down");
            }
            return null;
        }).when(audit).record(anyLong(), any(), any(), any(), any(), any(), any(), any());
        try {
            assertThrows(IllegalStateException.class,
                    () -> userService.create(admin, onboardingRequest(username, receipt)));
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from app_user where username=?", Integer.class, username));
            assertFalse(contractRepository.existsByAttachmentObjectKey(key));
        } finally {
            cleanupApiUsers(username);
            users.cleanupDatabase();
        }
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("同一凭据并发创建仅一人成功")
    void sameReceiptConcurrentOnlyOneSucceeds() throws Exception {
        var admin = users.create(Role.ADMIN);
        String receipt = "receipt-" + UUID.randomUUID();
        String key = "employee-contracts/pending/" + admin.id() + "/" + UUID.randomUUID() + ".pdf";
        when(attachments.verifyPending(anyString(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
        String firstUser = "concurrent-a-" + UUID.randomUUID();
        String secondUser = "concurrent-b-" + UUID.randomUUID();
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<UserDtos.InitialPasswordDelivered> first =
                    pool.submit(() -> userService.create(admin, onboardingRequest(firstUser, receipt)));
            Future<UserDtos.InitialPasswordDelivered> second =
                    pool.submit(() -> userService.create(admin, onboardingRequest(secondUser, receipt)));
            int success = 0;
            int rejected = 0;
            for (Future<UserDtos.InitialPasswordDelivered> future : List.of(first, second)) {
                try {
                    future.get(20, TimeUnit.SECONDS);
                    success++;
                } catch (java.util.concurrent.ExecutionException ex) {
                    assertTrue(ex.getCause() instanceof BusinessException, ex.getCause().toString());
                    rejected++;
                }
            }
            assertEquals(1, success);
            assertEquals(1, rejected);
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from employee_contract where attachment_object_key=?",
                    Integer.class, key));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from app_user where username in (?,?)",
                    Integer.class, firstUser, secondUser));
        } finally {
            pool.shutdownNow();
            cleanupApiUsers(firstUser, secondUser);
            users.cleanupDatabase();
        }
    }

    private UserDtos.CreateRequest onboardingRequest(String username, String receipt) {
        try {
            return json.readValue("""
                    {
                      "username": "%s",
                      "realName": "李四",
                      "idCard": "%s",
                      "email": null,
                      "phone": "13800138000",
                      "mbti": "infj",
                      "contract": {
                        "contractNo": "HT-%s",
                        "termType": "FIXED",
                        "signedOn": "2026-01-01",
                        "startsOn": "2026-01-01",
                        "endsOn": "2026-12-31",
                        "salary": "8888.50",
                        "uploadReceipt": "%s"
                      }
                    }
                    """.formatted(username, syntheticIdCard(), username, receipt),
                    UserDtos.CreateRequest.class);
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    private static String syntheticIdCard() {
        String prefix = String.format(java.util.Locale.ROOT, "110105%04d%02d%02d%03d",
                1990, 1, 1, (int) (Math.abs(UUID.randomUUID().getMostSignificantBits()) % 1000));
        int[] weights = {7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2};
        int sum = 0;
        for (int i = 0; i < weights.length; i++) {
            sum += Character.digit(prefix.charAt(i), 10) * weights[i];
        }
        return prefix + "10X98765432".charAt(sum % 11);
    }

    private void stubUpload(String key) {
        when(attachments.verify(anyString(), anyLong(), anyLong())).thenReturn(
                new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                        Instant.now().plusSeconds(3600)));
    }

    private void stubUploadsByReceipt() {
        when(attachments.verify(anyString(), anyLong(), anyLong())).thenAnswer(invocation -> {
            String receipt = invocation.getArgument(0);
            long targetUserId = invocation.getArgument(2);
            return new EmployeeContractAttachments.Uploaded(
                    uploadKey(receipt, targetUserId), 10, "sha", Instant.now(),
                    Instant.now().plusSeconds(3600));
        });
    }

    private EmployeeContractDtos.CreateRequest fixed(String no, String start, String end,
                                                     String receipt) {
        return new EmployeeContractDtos.CreateRequest(no, "FIXED",
                LocalDate.parse(start), LocalDate.parse(start),
                end == null ? null : LocalDate.parse(end), "12000", receipt);
    }

    private EmployeeContractDtos.CreateRequest fixed(String no, String start, String end,
                                                     String receipt, String salary) {
        return new EmployeeContractDtos.CreateRequest(no, "FIXED",
                LocalDate.parse(start), LocalDate.parse(start),
                end == null ? null : LocalDate.parse(end), salary, receipt);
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
                "HT-2", "INDEFINITE", LocalDate.parse("2026-01-01"), LocalDate.parse("2027-01-01"),
                null, "12000.5", "r2"));

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='employee_contract' and column_name in "
                        + "('status','active','days_remaining')", Integer.class));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=? and ends_on is null",
                Integer.class, userId));
        assertEquals(java.sql.Date.valueOf("2027-01-01"), jdbc.queryForObject(
                "select starts_on from employee_contract where user_id=? and ends_on is null",
                java.sql.Date.class, userId));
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
                        LocalDate.parse("2026-01-01"), LocalDate.of(2027, 1, 1), "12000", "r")));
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
        // 服务层加入测试事务后不会每个方法单独提交；用真实 flush 让 JDBC 读取
        // 看到本事务已写入的 disabled_at，不修改生产事务为测试强制提交。
        entityManager.flush();
        Timestamp first = jdbc.queryForObject(
                "select disabled_at from employee_contract where contract_id=?",
                Timestamp.class, created.contractId());
        assertNotNull(first);
        contracts.disable(admin, userId, created.contractId());
        entityManager.flush();
        Timestamp second = jdbc.queryForObject(
                "select disabled_at from employee_contract where contract_id=?",
                Timestamp.class, created.contractId());
        assertEquals(first, second);
        assertEquals("DISABLED", contracts.detail(admin, userId, created.contractId()).status());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where contract_id=?", Integer.class,
                created.contractId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where contract_id=? and attachment_object_key=?",
                Integer.class, created.contractId(), "emp-key-disable"));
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
                        LocalDate.parse("2026-01-01"), null, "12000", "r"));
        stubUpload("emp-key-overlap");
        assertThrows(BusinessException.class, () -> contracts.create(admin, userId,
                fixed("U2", "2027-01-01", "2027-12-31", "r")));

        contracts.disable(admin, userId, first.contractId());
        stubUpload("emp-key-after");
        contracts.create(admin, userId, fixed("U3", "2027-01-01", "2027-12-31", "r"));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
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
    @DisplayName("未来合同默认选最早未生效而非首屏")
    void defaultContractPrefersEarliestPending() {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUpload("emp-key-old");
        EmployeeContractDtos.Item old = contracts.create(admin, userId,
                fixed("OLD", "2010-01-01", "2010-12-31", "r"));
        contracts.disable(admin, userId, old.contractId());
        stubUpload("emp-key-pending-late");
        EmployeeContractDtos.Item late = contracts.create(admin, userId,
                fixed("P-LATE", "2092-01-01", "2092-12-31", "r"));
        stubUpload("emp-key-pending-early");
        EmployeeContractDtos.Item early = contracts.create(admin, userId,
                fixed("P-EARLY", "2091-01-01", "2091-12-31", "r"));

        EmployeeContractDtos.Page page = contracts.page(admin, userId, 0, 2);
        assertEquals(3, page.total());
        assertEquals(early.contractId(), (long) page.defaultContractId());
        assertEquals(late.contractId(), page.items().get(0).contractId());
        assertEquals(early.contractId(), page.items().get(1).contractId());
        assertEquals("PENDING", contracts.detail(admin, userId, early.contractId()).status());
        assertEquals("PENDING", contracts.detail(admin, userId, late.contractId()).status());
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
        BusinessException changed = assertThrows(BusinessException.class,
                () -> contracts.create(admin, userId,
                        fixed("CHANGED", "2026-01-01", "2026-12-31", "r")));
        assertEquals(409, changed.status());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
        assertEquals(first.contractId(),
                contracts.detail(admin, userId, first.contractId()).contractId());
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
    @DisplayName("并发新增和停用")
    void concurrentCreate() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUploadsByReceipt();

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<String>> results = new ArrayList<>();
        for (int i = 0; i < 2; i++) {
            final int index = i;
            results.add(pool.submit(() -> {
                start.await();
                try {
                    contracts.create(admin, userId, fixed("C" + index, "2026-01-01",
                            "2026-12-31", "r" + index));
                    return "r" + index;
                } catch (BusinessException conflict) {
                    assertEquals(409, conflict.status());
                    return null;
                }
            }));
        }
        start.countDown();
        List<String> winners = new ArrayList<>();
        for (Future<String> future : results) {
            String winner = future.get(30, TimeUnit.SECONDS);
            if (winner != null) {
                winners.add(winner);
            }
        }
        pool.shutdownNow();

        assertEquals(1, winners.size(), "重叠并发只能有一个成功");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=? and disabled_at is null",
                Integer.class, userId));
        String storedKey = jdbc.queryForObject(
                "select attachment_object_key from employee_contract where user_id=?",
                String.class, userId);
        assertEquals(uploadKey(winners.get(0), userId), storedKey,
                "成功请求必须使用自己的 receipt/object，不能被另一请求覆盖");
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("停用先获锁后新增按最新事实放行")
    void disableLocksBeforeCreate() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        long userId = admin.id();
        stubUploadsByReceipt();
        EmployeeContractDtos.Item first = contracts.create(admin, userId,
                fixed("LOCK-A", "2026-01-01", "2026-12-31", "r-lock-a"));

        CountDownLatch disabledInTx = new CountDownLatch(1);
        CountDownLatch releaseCommit = new CountDownLatch(1);
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        Future<?> disabling = pool.submit(() -> tx.executeWithoutResult(status -> {
            contracts.disable(admin, userId, first.contractId());
            disabledInTx.countDown();
            try {
                if (!releaseCommit.await(10, TimeUnit.SECONDS)) {
                    throw new IllegalStateException("timed out waiting to commit disable");
                }
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new IllegalStateException(ex);
            }
        }));
        assertTrue(disabledInTx.await(10, TimeUnit.SECONDS));
        Future<Boolean> adding = pool.submit(() -> {
            try {
                contracts.create(admin, userId, fixed("LOCK-B", "2026-06-01",
                        "2026-12-31", "r-lock-b"));
                return true;
            } catch (BusinessException conflict) {
                return false;
            }
        });
        Thread.sleep(400);
        assertFalse(adding.isDone(), "新增必须在停用事务持锁期间等待，而不是抢先写入");
        releaseCommit.countDown();
        disabling.get(30, TimeUnit.SECONDS);
        assertTrue(adding.get(30, TimeUnit.SECONDS), "停用提交后新增应按最新事实成功");
        pool.shutdownNow();

        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where contract_id=? and disabled_at is not null",
                Integer.class, first.contractId()));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class, userId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=? and contract_no='LOCK-B' "
                        + "and attachment_object_key=?",
                Integer.class, userId, uploadKey("r-lock-b", userId)));
    }

    @Test
    @DisplayName("提醒边界和批量范围")
    void reminders() {
        UserFact admin = users.create(Role.ADMIN);
        LocalDate today = businessDate.today();
        stubUploadsByReceipt();
        record Case(String no, long userId, LocalDate start, LocalDate end, boolean disable) {
        }
        List<Case> cases = new ArrayList<>();
        long[] offsets = {31, 30, 1, 0, -1};
        for (long offset : offsets) {
            UserFact user = users.create(Role.EMPLOYEE);
            LocalDate start = today.minusDays(10);
            LocalDate end = today.plusDays(offset);
            contracts.create(admin, user.id(), new EmployeeContractDtos.CreateRequest(
                    "REM-" + offset, "FIXED", start, start, end, "12000", "rem-" + offset));
            cases.add(new Case("REM-" + offset, user.id(), start, end, false));
        }
        UserFact pending = users.create(Role.EMPLOYEE);
        contracts.create(admin, pending.id(), new EmployeeContractDtos.CreateRequest(
                "REM-PENDING", "FIXED", today.plusDays(5), today.plusDays(5),
                today.plusDays(20), "12000", "rem-pending"));
        UserFact disabled = users.create(Role.EMPLOYEE);
        EmployeeContractDtos.Item disabledContract = contracts.create(admin, disabled.id(),
                new EmployeeContractDtos.CreateRequest("REM-DISABLED", "FIXED",
                        today.minusDays(10), today.minusDays(10), today.plusDays(1),
                        "12000", "rem-disabled"));
        contracts.disable(admin, disabled.id(), disabledContract.contractId());
        UserFact indefinite = users.create(Role.EMPLOYEE);
        contracts.create(admin, indefinite.id(), new EmployeeContractDtos.CreateRequest(
                "REM-INDEFINITE", "INDEFINITE", today.minusDays(10), today.minusDays(10),
                null, "12000", "rem-indefinite"));

        List<Long> ids = new ArrayList<>();
        for (Case item : cases) {
            ids.add(item.userId());
        }
        ids.add(pending.id());
        ids.add(disabled.id());
        ids.add(indefinite.id());
        UserFact noContract = users.create(Role.EMPLOYEE);
        UserFact departed = users.create(Role.EMPLOYEE);
        jdbc.update("UPDATE app_user SET status = 'DISABLED' WHERE user_id = ?", departed.id());
        entityManager.clear();
        ids.add(noContract.id());
        ids.add(departed.id());
        ids.add(Long.MAX_VALUE);
        ids.add(cases.get(0).userId());
        ids.add(0L);
        ids.add(-1L);
        Mockito.clearInvocations(contractRepository, userRepository);
        EmployeeContractDtos.ReminderResponse response = contracts.reminders(admin, ids);
        assertEquals(today, response.asOfDate());
        assertEquals(6, response.items().size());
        assertEquals(30, response.items().stream()
                .filter(item -> item.userId() == cases.get(1).userId())
                .findFirst().orElseThrow().daysRemaining());
        assertEquals(1, response.items().stream()
                .filter(item -> item.userId() == cases.get(2).userId())
                .findFirst().orElseThrow().daysRemaining());
        assertEquals(0, response.items().stream()
                .filter(item -> item.userId() == cases.get(3).userId())
                .findFirst().orElseThrow().daysRemaining());
        assertTrue(response.items().stream().noneMatch(item ->
                item.userId() == cases.get(0).userId()));
        assertEquals(EmployeeContractReminderKind.EXPIRED, response.items().stream()
                .filter(item -> item.userId() == cases.get(4).userId()).findFirst().orElseThrow().kind());
        assertEquals(EmployeeContractReminderKind.NO_VALID_CONTRACT, response.items().stream()
                .filter(item -> item.userId() == disabled.id()).findFirst().orElseThrow().kind());
        assertEquals(EmployeeContractReminderKind.NO_CONTRACT, response.items().stream()
                .filter(item -> item.userId() == noContract.id()).findFirst().orElseThrow().kind());
        assertTrue(response.items().stream().noneMatch(item -> item.userId() == departed.id()
                || item.userId() == Long.MAX_VALUE));
        verify(userRepository, times(1)).findByIdInAndStatus(any(), org.mockito.ArgumentMatchers.eq(AccountStatus.ENABLED));
        verify(contractRepository, times(1)).findByUserIdIn(any());
        assertNull(contracts.reminders(admin, List.of(0L, -1L)).items().stream().findAny()
                .orElse(null));
    }

    @Test
    @DisplayName("合法月薪入库与读回")
    void salaryPersistedAndReturned() {
        UserFact admin = users.create(Role.ADMIN);
        UserFact fixedUser = users.create(Role.EMPLOYEE);
        UserFact indefiniteUser = users.create(Role.EMPLOYEE);
        UserFact maxUser = users.create(Role.EMPLOYEE);

        stubUpload("emp-key-salary-fixed");
        EmployeeContractDtos.Item fixed = contracts.create(admin, fixedUser.id(),
                fixed("SAL-FIXED", "2026-01-01", "2026-12-31", "r-fixed", "12000"));
        assertEquals("12000.00", fixed.salary());
        assertEquals("12000.00",
                contracts.detail(admin, fixedUser.id(), fixed.contractId()).salary());
        assertEquals("12000.00",
                contracts.page(admin, fixedUser.id(), 0, 10).items().get(0).salary());
        assertEquals(new BigDecimal("12000.00"), jdbc.queryForObject(
                "select salary from employee_contract where contract_id=?", BigDecimal.class,
                fixed.contractId()));

        stubUpload("emp-key-salary-indefinite");
        EmployeeContractDtos.Item indefinite = contracts.create(admin, indefiniteUser.id(),
                new EmployeeContractDtos.CreateRequest("SAL-INDEFINITE", "INDEFINITE",
                        LocalDate.parse("2026-01-01"), LocalDate.parse("2026-01-01"),
                        null, "12000.5", "r-indefinite"));
        assertEquals("12000.50", indefinite.salary());
        assertEquals("12000.50",
                contracts.detail(admin, indefiniteUser.id(), indefinite.contractId()).salary());
        assertEquals(new BigDecimal("12000.50"), jdbc.queryForObject(
                "select salary from employee_contract where contract_id=?", BigDecimal.class,
                indefinite.contractId()));

        stubUpload("emp-key-salary-max");
        EmployeeContractDtos.Item max = contracts.create(admin, maxUser.id(),
                fixed("SAL-MAX", "2026-01-01", "2026-12-31", "r-max",
                        "9999999999999999.99"));
        assertEquals("9999999999999999.99", max.salary());
        assertEquals(new BigDecimal("9999999999999999.99"), jdbc.queryForObject(
                "select salary from employee_contract where contract_id=?", BigDecimal.class,
                max.contractId()));
    }

    @Test
    @DisplayName("非法月薪整单拒绝")
    void salaryValidationRejects() {
        UserFact admin = users.create(Role.ADMIN);
        UserFact target = users.create(Role.EMPLOYEE);
        stubUpload("emp-key-salary-bad");
        List<String> invalid = new ArrayList<>();
        invalid.add(null);
        invalid.add("");
        invalid.add("   ");
        invalid.add("0");
        invalid.add("-1");
        invalid.add("12.345");
        invalid.add("1e3");
        invalid.add("12345678901234567");
        invalid.add("10000000000000000.00");
        for (String salary : invalid) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> contracts.create(admin, target.id(),
                            fixed("SAL-BAD", "2026-01-01", "2026-12-31", "r-bad", salary)));
            assertEquals(400, failure.status());
            assertEquals("VALIDATION_FAILED", failure.code());
            assertTrue(failure.fields().containsKey("salary"), String.valueOf(salary));
        }
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from employee_contract where user_id=?", Integer.class,
                target.id()));
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    @DisplayName("旧测试合同清退后单向升级薪资")
    void salaryMigrationClearsLegacyContracts() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        String table = "employee_contract_mig_" + suffix;
        try {
            jdbc.execute("CREATE TABLE " + table + " ("
                    + "contract_id BIGINT NOT NULL AUTO_INCREMENT,"
                    + "user_id BIGINT NOT NULL,"
                    + "attachment_object_key VARCHAR(255) NOT NULL,"
                    + "contract_no VARCHAR(64) NOT NULL,"
                    + "term_type VARCHAR(16) NOT NULL,"
                    + "signed_on DATE NOT NULL,"
                    + "starts_on DATE NOT NULL,"
                    + "ends_on DATE NULL,"
                    + "disabled_at DATETIME(3) NULL,"
                    + "created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),"
                    + "updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),"
                    + "PRIMARY KEY (contract_id),"
                    + "UNIQUE KEY uk_" + table + "_object (attachment_object_key)"
                    + ") ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
            jdbc.update("INSERT INTO " + table
                            + "(user_id,attachment_object_key,contract_no,term_type,signed_on,starts_on,ends_on) "
                            + "VALUES(?,?,?,?,?,?,?)",
                    admin.id(), "legacy-" + suffix, "LEGACY-1", "FIXED",
                    java.sql.Date.valueOf("2025-01-01"), java.sql.Date.valueOf("2025-01-01"),
                    java.sql.Date.valueOf("2025-12-31"));
            String sql;
            try (var in = EmployeeContractMysqlTest.class.getResourceAsStream(
                    "/db/migration/V69__employee_contract_salary.sql")) {
                assertNotNull(in);
                sql = new String(in.readAllBytes(), StandardCharsets.UTF_8)
                        .replace("employee_contract", table)
                        .replace("ck_" + table + "_salary", "ck_" + table + "_salary");
            }
            String withoutComments = java.util.Arrays.stream(sql.split("\\R"))
                    .filter(line -> !line.trim().startsWith("--"))
                    .collect(java.util.stream.Collectors.joining("\n"));
            for (String statement : withoutComments.split(";")) {
                if (!statement.trim().isEmpty()) {
                    jdbc.execute(statement);
                }
            }
            assertEquals(0, jdbc.queryForObject("select count(*) from " + table, Integer.class));
            assertEquals(1, jdbc.queryForObject(
                    "select count(*) from app_user where user_id=?", Integer.class, admin.id()));
            assertEquals("decimal(18,2)", jdbc.queryForObject(
                    "select column_type from information_schema.columns where table_schema=database() "
                            + "and table_name=? and column_name='salary'",
                    String.class, table));
            assertEquals("NO", jdbc.queryForObject(
                    "select is_nullable from information_schema.columns where table_schema=database() "
                            + "and table_name=? and column_name='salary'",
                    String.class, table));
            jdbc.update("INSERT INTO " + table
                            + "(user_id,attachment_object_key,contract_no,term_type,signed_on,starts_on,"
                            + "ends_on,salary) VALUES(?,?,?,?,?,?,?,?)",
                    admin.id(), "new-" + suffix, "NEW-1", "FIXED",
                    java.sql.Date.valueOf("2026-01-01"), java.sql.Date.valueOf("2026-01-01"),
                    java.sql.Date.valueOf("2026-12-31"), new BigDecimal("12000.00"));
            assertEquals(new BigDecimal("12000.00"), jdbc.queryForObject(
                    "select salary from " + table + " where contract_no='NEW-1'", BigDecimal.class));
            assertThrows(org.springframework.dao.DataAccessException.class,
                    () -> jdbc.update("INSERT INTO " + table
                                    + "(user_id,attachment_object_key,contract_no,term_type,signed_on,starts_on,"
                                    + "ends_on,salary) VALUES(?,?,?,?,?,?,?,?)",
                            admin.id(), "zero-" + suffix, "ZERO-1", "FIXED",
                            java.sql.Date.valueOf("2027-01-01"), java.sql.Date.valueOf("2027-01-01"),
                            java.sql.Date.valueOf("2027-12-31"), BigDecimal.ZERO));
            assertThrows(org.springframework.dao.DataAccessException.class,
                    () -> jdbc.update("INSERT INTO " + table
                                    + "(user_id,attachment_object_key,contract_no,term_type,signed_on,starts_on,"
                                    + "ends_on,salary) VALUES(?,?,?,?,?,?,?,?)",
                            admin.id(), "neg-" + suffix, "NEG-1", "FIXED",
                            java.sql.Date.valueOf("2028-01-01"), java.sql.Date.valueOf("2028-01-01"),
                            java.sql.Date.valueOf("2028-12-31"), new BigDecimal("-1.00")));
        } finally {
            jdbc.execute("DROP TABLE IF EXISTS " + table);
        }
    }
}
