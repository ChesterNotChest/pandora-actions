package com.pandora.server.tests.UserTest;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.UserModule.AdminSetupService;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.jdbc.core.JdbcTemplate;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

class AdminSetupFixedCodeTest {
    @ParameterizedTest
    @ValueSource(strings = {"dev", "prod"})
    void fixedCodeIgnoresLegacySettingsInBothProfiles(String profile) {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        new ApplicationContextRunner()
                .withInitializer(context -> context.getEnvironment().setActiveProfiles(profile))
                .withPropertyValues("ADMIN_SETUP_CODE_SHA256=old-configured-value")
                .withBean(JdbcTemplate.class, () -> jdbc)
                .withBean(UserRepository.class, () -> mock(UserRepository.class))
                .withBean(LoginAttemptGuard.class, () -> mock(LoginAttemptGuard.class))
                .withBean(ConditionalReadRevisions.class, () -> mock(ConditionalReadRevisions.class))
                .withUserConfiguration(AdminSetupService.class)
                .run(context -> {
                    AdminSetupService setup = context.getBean(AdminSetupService.class);
                    clearInvocations(jdbc);
                    var rejected = assertThrows(BusinessException.class,
                            () -> setup.register(request("old-configured-value"), "fixture"));
                    assertEquals(403, rejected.status());
                    verifyNoInteractions(jdbc);

                    when(jdbc.queryForObject(
                            "SELECT completed_at IS NULL FROM admin_setup WHERE id = 1 FOR UPDATE", Boolean.class))
                            .thenReturn(false);
                    var consumed = assertThrows(BusinessException.class,
                            () -> setup.register(request("yuyebuhuiting_012"), "fixture"));
                    assertEquals(409, consumed.status());
                });
    }

    @Test
    void repeatedWrongSetupCodesAreRateLimitedBeforeDatabaseReads() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        UserRepository users = mock(UserRepository.class);
        LoginAttemptGuard guard = new LoginAttemptGuard(
                Clock.fixed(Instant.parse("2026-01-01T00:00:00Z"), ZoneOffset.UTC),
                5, 3, 900, 900, 3600);
        AdminSetupService setup = new AdminSetupService(jdbc, users, guard);

        for (int attempt = 0; attempt < 3; attempt++) {
            var rejected = assertThrows(BusinessException.class,
                    () -> setup.register(request("wrong-code"), "198.51.100.10"));
            assertEquals(403, rejected.status());
        }
        var limited = assertThrows(BusinessException.class,
                () -> setup.register(request("wrong-code"), "198.51.100.10"));
        assertEquals(429, limited.status());
        verifyNoInteractions(jdbc, users);
    }

    private static AdminSetupService.Registration request(String code) {
        return new AdminSetupService.Registration("test-admin", "测试管理员", "test-password", null, null, code);
    }
}
