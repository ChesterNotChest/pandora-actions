package com.pandora.server.repositories;

import com.pandora.server.schema.User;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;
import java.util.Optional;

@Repository
@Transactional
public class UserRepository {
    private final EntityManager em;
    private final PasswordCodec passwords;
    public UserRepository(EntityManager em, PasswordCodec passwords) { this.em = em; this.passwords = passwords; }
    public Optional<User> find(long id) { return Optional.ofNullable(em.find(User.class, id)); }
    public Optional<User> lock(long id) { return Optional.ofNullable(em.find(User.class, id, LockModeType.PESSIMISTIC_WRITE)); }
    /** 所有账号建立/引导和改密路径调用这个入口；不接受预先散列。 */
    public User create(User user, char[] rawPassword) {
        writePassword(user, rawPassword); em.persist(user); return user;
    }
    public void writePassword(User user, char[] rawPassword) {
        user.replacePasswordHash(passwords.encode(rawPassword));
    }
    public boolean verify(User user, char[] rawPassword) { return passwords.matches(rawPassword, user.getPasswordHash()); }
    public void upgradeIfNeeded(User user, char[] rawPassword) {
        if (passwords.needsUpgrade(user.getPasswordHash())) writePassword(user, rawPassword);
    }
}
