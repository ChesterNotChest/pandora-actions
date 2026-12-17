package com.pandora.server.tests.shared;


import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.services.UserModule.PasswordPolicy;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;

import static org.junit.jupiter.api.Assertions.*;

/** Equivalence classes and exact limits; each method is one independently reported case. */
public class CoreInputPartitionTest {

    @Test void pagingNormal() {
        assertDoesNotThrow(() -> Paging.requireValid(2, 20));
    }

    @Test void pagingLowerBoundary() {
        assertDoesNotThrow(() -> Paging.requireValid(0, 1));
    }

    @Test void pagingUpperBoundary() {
        assertDoesNotThrow(() -> Paging.requireValid(0, 100));
    }

    @Test void pagingNegativePageRejected() {
        ApiException failure = assertThrows(ApiException.class, () -> Paging.requireValid(-1, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals(java.util.Set.of("page"), failure.getFields().keySet());
    }

    @Test void pagingZeroSizeRejected() {
        ApiException failure = assertThrows(ApiException.class, () -> Paging.requireValid(0, 0));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals(java.util.Set.of("size"), failure.getFields().keySet());
    }

    @Test void pagingSizeAboveMaxRejected() {
        ApiException failure = assertThrows(ApiException.class, () -> Paging.requireValid(0, 101));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals(java.util.Set.of("size"), failure.getFields().keySet());
    }


    @Test void pagingOffsetOverflowRejected() {
        assertDoesNotThrow(() -> Paging.requireSafeOffset(0, 100));
        assertDoesNotThrow(() -> Paging.requireSafeOffset(Integer.MAX_VALUE / 100, 100));
        ApiException failure = assertThrows(ApiException.class,
                () -> Paging.requireSafeOffset(Integer.MAX_VALUE, 100));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals(java.util.Set.of("page"), failure.getFields().keySet());
        org.junit.jupiter.api.Assertions.assertTrue(
                Paging.beyondIntOffset((long) Integer.MAX_VALUE * 100));
        org.junit.jupiter.api.Assertions.assertFalse(Paging.beyondIntOffset(Integer.MAX_VALUE));
        // page=size=Integer.MAX_VALUE：size 虽超上限，偏移溢出仍优先归到 page。
        ApiException both = assertThrows(ApiException.class,
                () -> Paging.requireSafeOffset(Integer.MAX_VALUE, Integer.MAX_VALUE));
        assertEquals(ErrorCode.VALIDATION_FAILED, both.getCode());
        assertEquals(java.util.Set.of("page"), both.getFields().keySet());
        // 仅 size 超限、偏移不溢出时仍归到 size。
        ApiException sizeOnly = assertThrows(ApiException.class,
                () -> Paging.requireSafeOffset(0, Integer.MAX_VALUE));
        assertEquals(java.util.Set.of("size"), sizeOnly.getFields().keySet());
    }

    @Test void passwordNormal() {
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("normal-9!"));
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("a".repeat(40)));
    }

    @Test void passwordMinimumBoundary() {
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("12345678"));
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("123456789"));
    }

    @Test void passwordBelowMinimumRejected() {
        BusinessException failure = assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable("1234567"));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertEquals(java.util.Set.of("newPassword"), failure.fields().keySet());
    }

    @Test void passwordMaximumBoundary() {
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("a".repeat(71)));
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("a".repeat(72)));
    }

    @Test void passwordAboveMaximumRejected() {
        BusinessException failure = assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable("a".repeat(73)));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("newPassword"));
    }

    @Test void passwordNullRejected() {
        BusinessException failure = assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable(null));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("newPassword"));
    }

    @Test void passwordBlankRejected() {
        BusinessException failure = assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable("        "));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("newPassword"));
    }

    @Test void passwordMultibyteMaximumBoundary() {
        String raw = "汉".repeat(24);
        assertEquals(72, raw.getBytes(StandardCharsets.UTF_8).length);
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(raw));
    }

    @Test void passwordMultibyteOverflowRejected() {
        String raw = "汉".repeat(25);
        assertEquals(75, raw.getBytes(StandardCharsets.UTF_8).length);
        BusinessException failure = assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable(raw));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("newPassword"));
    }

    @Test void passwordUtf16MinimumBoundary() {
        String raw = "😀".repeat(4);
        assertEquals(8, raw.length());
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(raw));
    }

    // No external input: test observable properties rather than fabricate invalid inputs.
    @Test void generateInitialHasRequiredLength() {
        assertEquals(12, PasswordPolicy.generateInitial().length());
    }

    @Test void generateInitialUsesHumanReadableAlphabet() {
        String password = PasswordPolicy.generateInitial();
        assertTrue(password.matches("[ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^&*_-]{12}"));
    }

    @Test void generateInitialMeetsPolicy() {
        String password = PasswordPolicy.generateInitial();
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(password));
    }
}
