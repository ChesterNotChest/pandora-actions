package com.pandora.server.tests.UserTest;
import com.pandora.server.repositories.UserRepository.UserRepository;


import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 口令契约：带盐、不可逆、唯一入口、不双重散列、参数可升级。
 *
 * <p>这些断言直接落在 {@code UserRepository} 的默认方法上 —— 也就是生产
 * 代码里那条唯一入口，不是另写的替身逻辑。
 */
public class PasswordContractTest {

    private final InMemoryUserRepository repository = new InMemoryUserRepository();

    private User user(String username) {
        return new User(username, username + "姓名", Position.STAFF);
    }

    @Test
    @DisplayName("落库的是带盐散列，不含明文")
    void storedValueIsSaltedHash() {
        User user = user("alice");

        repository.saveWithPassword(user, "correct-horse-battery");

        assertFalse(user.getPasswordHash().contains("correct-horse-battery"));
        assertTrue(user.getPasswordHash().startsWith("$2"));
        assertTrue(user.getPasswordHash().length() >= 60);
    }

    @Test
    @DisplayName("同一口令两次入库不可比：盐不同，散列不同")
    void samePasswordDifferentHashes() {
        User first = user("alice");
        User second = user("bob");

        repository.saveWithPassword(first, "same-password");
        repository.saveWithPassword(second, "same-password");

        assertNotEquals(first.getPasswordHash(), second.getPasswordHash());
    }

    @Test
    @DisplayName("校验以存储散列比对：正确接受、错误拒绝")
    void matchesAgainstStoredHash() {
        User user = user("alice");
        repository.saveWithPassword(user, "correct-horse");

        assertTrue(repository.passwordMatches(user, "correct-horse"));
        assertFalse(repository.passwordMatches(user, "correct-hors"));
        assertFalse(repository.passwordMatches(user, null));
    }

    @Test
    @DisplayName("不双重散列：重写一次后仍只有一个散列层")
    void rewritingDoesNotDoubleHash() {
        User user = user("alice");
        repository.saveWithPassword(user, "first-password");
        String afterFirst = user.getPasswordHash();

        repository.saveWithPassword(user, "second-password");

        assertNotEquals(afterFirst, user.getPasswordHash());
        // 新散列与新明文匹配；若发生过双重散列，这里会失败。
        assertTrue(repository.passwordMatches(user, "second-password"));
        assertFalse(repository.passwordMatches(user, "first-password"));
        assertTrue(user.getPasswordHash().startsWith("$2"));
        assertTrue(user.getPasswordHash().length() < 100);
    }

    @Test
    @DisplayName("空口令不接受：口令不能写成一个空串")
    void emptyPasswordIsRejected() {
        User user = user("alice");

        assertThrows(IllegalArgumentException.class, () -> repository.saveWithPassword(user, ""));
        assertThrows(IllegalArgumentException.class, () -> repository.saveWithPassword(user, null));
    }

    @Test
    @DisplayName("当前参数下的散列不需要升级")
    void currentParameterNeedsNoUpgrade() {
        User user = user("alice");
        repository.saveWithPassword(user, "correct-horse");

        assertFalse(repository.passwordNeedsUpgrade(user));
    }

    @Test
    @DisplayName("低于当前工作因子的旧散列会被标记为需要升级")
    void legacyHashNeedsUpgrade() {
        User user = user("alice");
        // 工作因子 4 的旧散列，等价于历史遗留数据。
        String legacy = new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(4)
                .encode("correct-horse");
        user.setPasswordHash(legacy);

        assertTrue(repository.passwordNeedsUpgrade(user));
        // 旧散列仍可校验：升级发生在下一次成功登录，不是靠拒绝登录。
        assertTrue(repository.passwordMatches(user, "correct-horse"));

        repository.saveWithPassword(user, "correct-horse");
        assertFalse(repository.passwordNeedsUpgrade(user));
    }

    @Test
    @DisplayName("对不存在的账号做等价比对：结果恒为否，但会真的跑一次散列")
    void unknownAccountComparisonAlwaysFails() {
        assertFalse(repository.passwordMatchesUnknown("anything"));
        assertFalse(repository.passwordMatchesUnknown(null));
        assertFalse(repository.passwordMatchesUnknown(""));
    }
}
