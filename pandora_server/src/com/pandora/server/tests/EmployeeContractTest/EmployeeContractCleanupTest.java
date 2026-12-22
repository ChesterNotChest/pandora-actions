package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.User;
import com.pandora.server.services.EmployeeContractCleanupService;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 合同附件清理的引用保护与宽限判定（对象替身，不触达 OSS）。
 */
public class EmployeeContractCleanupTest {

    private static final Instant NOW = Instant.parse("2026-11-27T00:00:00Z");

    private PlatformTransactionManager txm;
    private OssStorage storage;
    private EmployeeContractAttachments attachments;
    private EmployeeContractRepository contracts;
    private UserRepository users;
    private UserLifecycleLockPort userLocks;
    private EmployeeContractCleanupService cleanup;

    @BeforeEach
    void setUp() {
        storage = mock(OssStorage.class);
        attachments = mock(EmployeeContractAttachments.class);
        contracts = mock(EmployeeContractRepository.class);
        users = mock(UserRepository.class);
        userLocks = mock(UserLifecycleLockPort.class);
        txm = mock(PlatformTransactionManager.class);
        when(txm.getTransaction(any(TransactionDefinition.class)))
                .thenReturn(new org.springframework.transaction.support.SimpleTransactionStatus());
        OssStorageProperties properties = new OssStorageProperties();
        properties.setKeyPrefix("test-prefix");
        cleanup = new EmployeeContractCleanupService(storage, attachments, contracts, users,
                userLocks, Clock.fixed(NOW, ZoneOffset.UTC), properties, txm,
                Duration.ofHours(1), 10, 1);
    }

    @Test
    @DisplayName("宽限外无引用才删除，宽限内跳过")
    void graceAndReferenceProtection() {
        String key = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(contracts.existsByAttachmentObjectKey(key)).thenReturn(false);
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(1)))), null));
        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, never()).delete(anyString());

        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(25)))), null));
        assertTrue(cleanup.runOnce() == 1);
        verify(attachments).delete(key);
    }


    @Test
    @DisplayName("跨轮越过已引用前页后回收后页孤儿")
    void scanAdvancesAcrossRounds() {
        String referenced = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        String orphan = "test-prefix/employee-contracts/8/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(users.findById(8L)).thenReturn(Optional.of(mock(User.class)));
        when(contracts.existsByAttachmentObjectKey(referenced)).thenReturn(true);
        when(contracts.existsByAttachmentObjectKey(orphan)).thenReturn(false);
        when(storage.list(anyString(), any(), eq(10)))
                .thenReturn(new OssStorage.Page(List.of(
                        new OssStorage.Entry(referenced, NOW.minus(Duration.ofHours(30)))), "c2"))
                .thenReturn(new OssStorage.Page(List.of(
                        new OssStorage.Entry(orphan, NOW.minus(Duration.ofHours(30)))), null));

        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, never()).delete(referenced);
        assertTrue(cleanup.runOnce() == 1);
        verify(attachments).delete(orphan);

        ArgumentCaptor<String> cursors = ArgumentCaptor.forClass(String.class);
        verify(storage, times(2)).list(eq("test-prefix/employee-contracts/"),
                cursors.capture(), eq(10));
        List<String> passed = cursors.getAllValues();
        assertNull(passed.get(0), "首轮必须从开头扫描");
        assertEquals("c2", passed.get(1), "第二轮必须实际传递上一页返回的游标");
    }

    @Test
    @DisplayName("扫描到末尾后下一轮重置游标")
    void scanResetsCursorAtEnd() {
        String referenced = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(contracts.existsByAttachmentObjectKey(referenced)).thenReturn(true);
        when(storage.list(anyString(), any(), eq(10)))
                .thenReturn(new OssStorage.Page(List.of(
                        new OssStorage.Entry(referenced, NOW.minus(Duration.ofHours(30)))), "c1"))
                .thenReturn(new OssStorage.Page(List.of(
                        new OssStorage.Entry(referenced, NOW.minus(Duration.ofHours(30)))), null))
                .thenReturn(new OssStorage.Page(List.of(), null));

        assertEquals(0, cleanup.runOnce());
        assertEquals(0, cleanup.runOnce());
        assertEquals(0, cleanup.runOnce());
        ArgumentCaptor<String> cursors = ArgumentCaptor.forClass(String.class);
        verify(storage, times(3)).list(anyString(), cursors.capture(), eq(10));
        assertNull(cursors.getAllValues().get(0));
        assertEquals("c1", cursors.getAllValues().get(1));
        assertNull(cursors.getAllValues().get(2), "末尾后必须从开头重新扫描");
    }

    @Test
    @DisplayName("已停用合同仍保护引用对象")
    void disabledContractReferenceProtectsObject() {
        String key = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        // disabled_at 非空的合同同样由 existsByAttachmentObjectKey 命中；
        // 清理只认可观察引用，不按状态跳过历史附件。
        when(contracts.existsByAttachmentObjectKey(key)).thenReturn(true);
        assertFalse(cleanup.deleteIfUnreferenced(7L, key));
        verify(attachments, never()).delete(key);
    }

    @Test
    @DisplayName("未知提交或锁失败不删除可能已引用对象")
    void unknownSubmitOrLockFailureKeepsObject() {
        String key = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(30)))), null));

        // 数据库提交结果不明：直接判定保留原错误，不删除；定时轮次则隔离该失败。
        when(contracts.existsByAttachmentObjectKey(key))
                .thenThrow(new IllegalStateException("unknown commit state"));
        org.junit.jupiter.api.Assertions.assertThrows(IllegalStateException.class,
                () -> cleanup.deleteIfUnreferenced(7L, key));
        assertEquals(0, cleanup.runOnce(), "未知提交由轮次隔离，不得删除对象");
        verify(attachments, never()).delete(key);

        // 行锁失败：直接判定仍抛出（原错误保持），轮次跳过对象供后续重试。
        doThrow(new IllegalStateException("row lock unavailable"))
                .when(userLocks).lock(7L);
        org.junit.jupiter.api.Assertions.assertThrows(IllegalStateException.class,
                () -> cleanup.deleteIfUnreferenced(7L, key));
        assertEquals(0, cleanup.runOnce(), "锁失败由轮次隔离，不得删除对象");
        verify(attachments, never()).delete(key);
    }

    @Test
    @DisplayName("删除失败保留对象，下一轮继续")
    void deleteFailureKeepsObjectForNextRound() {
        String key = "test-prefix/employee-contracts/9/" + UUID.randomUUID() + ".pdf";
        when(users.findById(9L)).thenReturn(Optional.of(mock(User.class)));
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(30)))), null));
        when(contracts.existsByAttachmentObjectKey(key)).thenReturn(false);
        org.mockito.Mockito.doThrow(new IllegalStateException("oss down"))
                .when(attachments).delete(key);

        assertTrue(cleanup.runOnce() == 0);
        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, org.mockito.Mockito.times(2)).delete(key);
    }

    @Test
    @DisplayName("读库失败时判定抛出，调用方不删除")
    void databaseFailureKeepsObject() {
        String key = "test-prefix/employee-contracts/9/" + UUID.randomUUID() + ".pdf";
        when(users.findById(9L)).thenReturn(Optional.of(mock(User.class)));
        when(contracts.existsByAttachmentObjectKey(key))
                .thenThrow(new IllegalStateException("db down"));
        org.junit.jupiter.api.Assertions.assertThrows(IllegalStateException.class,
                () -> cleanup.deleteIfUnreferenced(9L, key));
        verify(attachments, never()).delete(key);
    }
    @Test
    @DisplayName("已引用或用户不存在不删除")
    void referencedOrUnknownUserProtected() {
        String key = "test-prefix/employee-contracts/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(contracts.existsByAttachmentObjectKey(key)).thenReturn(true);
        assertFalse(cleanup.deleteIfUnreferenced(7L, key));
        verify(attachments, never()).delete(anyString());

        when(users.findById(8L)).thenReturn(Optional.empty());
        assertFalse(cleanup.deleteIfUnreferenced(8L, key));
        verify(attachments, never()).delete(anyString());
    }

    @Test
    @DisplayName("形状不完整或非本前缀的 Key 跳过")
    void malformedKeysSkipped() {
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry("test-prefix/employee-contracts/7/not-a-uuid.pdf",
                                NOW.minus(Duration.ofHours(30))),
                        new OssStorage.Entry("test-prefix/employee-contracts/abc/"
                                + UUID.randomUUID() + ".pdf",
                                NOW.minus(Duration.ofHours(30)))), null));
        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, never()).delete(anyString());
    }
    private String pendingObject() {
        String key = "test-prefix/employee-contracts/pending/7/" + UUID.randomUUID() + ".pdf";
        when(users.findById(7L)).thenReturn(Optional.of(mock(User.class)));
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(25)))), null));
        return key;
    }

    @Test
    void pendingGraceAndReferenceProtection() {
        String key = pendingObject();
        when(storage.list(anyString(), any(), eq(10))).thenReturn(
                new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(key, NOW.minus(Duration.ofHours(23))),
                        new OssStorage.Entry(key.replace("/7/", "/0/"), NOW.minus(Duration.ofDays(2))),
                        new OssStorage.Entry(key.replace("/7/", "/7/8/"), NOW.minus(Duration.ofDays(2)))),
                        null));
        assertTrue(cleanup.runOnce() == 0);
        verify(userLocks, never()).lock(7L);
        verify(attachments, never()).delete(anyString());
        String orphan = pendingObject();
        assertTrue(cleanup.runOnce() == 1);
        verify(attachments).delete(orphan);
    }

    @Test
    void pendingCleanupLocksUploaderRowBeforeReferenceCheck() {
        String key = pendingObject();
        assertTrue(cleanup.runOnce() == 1);
        var order = org.mockito.Mockito.inOrder(txm, userLocks, users, contracts, attachments);
        order.verify(txm).getTransaction(org.mockito.ArgumentMatchers.argThat(definition ->
                definition.getPropagationBehavior() == TransactionDefinition.PROPAGATION_REQUIRES_NEW
                && definition.getIsolationLevel() == TransactionDefinition.ISOLATION_READ_COMMITTED));
        order.verify(userLocks).lock(7L);
        order.verify(users).findById(7L);
        order.verify(contracts).existsByAttachmentObjectKey(key);
        order.verify(attachments).delete(key);
        order.verify(txm).commit(any());
    }

    @Test
    void pendingDisabledContractReferenceProtectsObject() {
        String key = pendingObject();
        when(contracts.existsByAttachmentObjectKey(key)).thenReturn(true);
        assertTrue(cleanup.runOnce() == 0);
        verify(userLocks).lock(7L);
        verify(attachments, never()).delete(key);
    }

    @Test
    void pendingDatabaseOrDeleteFailureKeepsObject() {
        String key = pendingObject();
        when(contracts.existsByAttachmentObjectKey(key))
                .thenThrow(new IllegalStateException("query")).thenReturn(false);
        doThrow(new IllegalStateException("delete")).doNothing().when(attachments).delete(key);
        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, never()).delete(key);
        assertTrue(cleanup.runOnce() == 0);
        assertTrue(cleanup.runOnce() == 1);
        verify(attachments, times(2)).delete(key);
    }

}
