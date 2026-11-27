package com.pandora.server.tests.UserTest;

import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.UserModule.PasswordPolicy;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

public class PasswordPolicyBoundaryTest {

    @Test
    void minimumRetainsUtf16LengthSemantics() {
        String fourEmoji = "\uD83D\uDE00".repeat(4);
        assertEquals(8, fourEmoji.length());
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(fourEmoji));
        // 只含小写字母、长度合规的口令不因缺少大写/数字/符号被拒。
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable("abcdefgh"));
        assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable("abcdefg"));
        assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable("        "));
    }

    @Test
    void maximumCountsUtf8Bytes() {
        String seventyTwoBytes = "\u6c49".repeat(24);
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(seventyTwoBytes));
        assertThrows(BusinessException.class,
                () -> PasswordPolicy.requireAcceptable(seventyTwoBytes + "a"));
    }
}
