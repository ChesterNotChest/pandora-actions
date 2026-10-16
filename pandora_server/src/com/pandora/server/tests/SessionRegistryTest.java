package com.pandora.server.tests;

import com.pandora.server.services.SessionRegistry;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 会话凭据：签发、解析、撤销、绝对到期。
 *
 * <p>这些断言守的是规格里那几句最难在代码里「看得见」的话：
 * 退出必须由<b>服务端</b>撤销、重复退出不恢复、过期凭据被拒。
 */
class SessionRegistryTest {

    private final MutableClock clock = new MutableClock();
    private SessionRegistry registry;

    @BeforeEach
    void setUp() {
        registry = new SessionRegistry(clock, 1);
    }

    @Test
    @DisplayName("签发的凭据可解析，且是不透明随机串")
    void issuedTokenResolves() {
        SessionRegistry.Session session = registry.issue(7L, SessionRegistry.Channel.FIELD);

        assertTrue(registry.resolve(session.token()).isPresent());
        assertEquals(7L, registry.resolve(session.token()).orElseThrow().userId().longValue());
        // 不透明：凭据本身足够长，且只含 URL 安全字符。
        assertTrue(session.token().length() >= 40);
        assertTrue(session.token().matches("[A-Za-z0-9_-]+"));
    }

    @Test
    @DisplayName("两次签发得到不同的凭据")
    void tokensAreUnique() {
        assertNotEquals(registry.issue(1L, SessionRegistry.Channel.FIELD).token(),
                registry.issue(1L, SessionRegistry.Channel.FIELD).token());
    }

    @Test
    @DisplayName("撤销后凭据不可用：退出是服务端动作")
    void revokedTokenNoLongerResolves() {
        SessionRegistry.Session session = registry.issue(3L, SessionRegistry.Channel.FIELD);

        registry.revoke(session.token());

        assertTrue(registry.resolve(session.token()).isEmpty());
    }

    @Test
    @DisplayName("重复退出不恢复：撤销是单向的")
    void repeatedRevokeKeepsRevoked() {
        SessionRegistry.Session session = registry.issue(3L, SessionRegistry.Channel.FIELD);

        registry.revoke(session.token());
        registry.revoke(session.token());
        registry.revoke(session.token());

        assertTrue(registry.resolve(session.token()).isEmpty());
    }

    @Test
    @DisplayName("绝对到期：到点即拒，不因刚用过而续期")
    void expiredTokenIsRejected() {
        SessionRegistry.Session session = registry.issue(5L, SessionRegistry.Channel.FIELD);
        assertTrue(registry.resolve(session.token()).isPresent());

        clock.advance(Duration.ofHours(1).plusSeconds(1));

        assertTrue(registry.resolve(session.token()).isEmpty());
    }

    @Test
    @DisplayName("无效与空白凭据按未认证处理")
    void unknownTokenIsRejected() {
        assertTrue(registry.resolve("not-a-token").isEmpty());
        assertTrue(registry.resolve("").isEmpty());
        assertTrue(registry.resolve(null).isEmpty());
    }

    @Test
    @DisplayName("撤销某人的全部会话：重置口令后旧凭据全部作废")
    void revokeAllOfUser() {
        SessionRegistry.Session first = registry.issue(9L, SessionRegistry.Channel.FIELD);
        SessionRegistry.Session second = registry.issue(9L, SessionRegistry.Channel.ADMIN);
        SessionRegistry.Session other = registry.issue(10L, SessionRegistry.Channel.FIELD);

        registry.revokeAllOf(9L);

        assertTrue(registry.resolve(first.token()).isEmpty());
        assertTrue(registry.resolve(second.token()).isEmpty());
        assertTrue(registry.resolve(other.token()).isPresent());
    }

    @Test
    @DisplayName("通道随凭据记录：管理端登录与员工端登录可区分")
    void channelIsRecorded() {
        SessionRegistry.Session field = registry.issue(1L, SessionRegistry.Channel.FIELD);
        SessionRegistry.Session admin = registry.issue(1L, SessionRegistry.Channel.ADMIN);

        assertEquals(SessionRegistry.Channel.FIELD,
                registry.resolve(field.token()).orElseThrow().channel());
        assertEquals(SessionRegistry.Channel.ADMIN,
                registry.resolve(admin.token()).orElseThrow().channel());
    }
}
