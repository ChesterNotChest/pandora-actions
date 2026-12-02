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
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 合同附件清理的引用保护与宽限判定（对象替身，不触达 OSS）。
 */
public class EmployeeContractCleanupTest {

    private static final Instant NOW = Instant.parse("2026-11-27T00:00:00Z");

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
        PlatformTransactionManager txm = mock(PlatformTransactionManager.class);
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
                .thenReturn(new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(referenced, NOW.minus(Duration.ofHours(30)))), "c2"))
                .thenReturn(new OssStorage.Page(java.util.List.of(
                        new OssStorage.Entry(orphan, NOW.minus(Duration.ofHours(30)))), null));

        assertTrue(cleanup.runOnce() == 0);
        verify(attachments, never()).delete(referenced);
        assertTrue(cleanup.runOnce() == 1);
        verify(attachments).delete(orphan);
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
}
