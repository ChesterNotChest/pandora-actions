package com.pandora.server.tests;

import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PasswordPolicy;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class PasswordPolicyBoundaryTest {

    @Test
    void minimumRetainsUtf16LengthSemantics() {
        String fourEmoji = "\uD83D\uDE00".repeat(4);
        assertEquals(8, fourEmoji.length());
        assertDoesNotThrow(() -> PasswordPolicy.requireAcceptable(fourEmoji));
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
