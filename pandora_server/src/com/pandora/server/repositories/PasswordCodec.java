package com.pandora.server.repositories;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;

/** PBKDF2-HMAC-SHA256：随机盐、可升级工作因子；只由凭据仓储写入入口使用。 */
@Component
public class PasswordCodec {
    private final int iterations;
    private final SecureRandom random = new SecureRandom();
    public PasswordCodec(@Value("${pandora.auth.password-iterations:600000}") int iterations) {
        if (iterations < 600000 || iterations > 10000000)
            throw new IllegalArgumentException("密码工作因子超出有效范围");
        this.iterations = iterations;
    }
    public String encode(char[] raw) {
        byte[] salt = new byte[16]; random.nextBytes(salt);
        return "pbkdf2-sha256$" + iterations + "$" + Base64.getEncoder().encodeToString(salt)
                + "$" + Base64.getEncoder().encodeToString(derive(raw, salt, iterations));
    }
    public boolean matches(char[] raw, String encoded) {
        try {
            String[] parts = encoded.split("\\$", -1);
            if (parts.length != 4 || !parts[0].equals("pbkdf2-sha256")) return false;
            int work = Integer.parseInt(parts[1]);
            if (work < 600000 || work > 10000000) return false;
            byte[] salt = Base64.getDecoder().decode(parts[2]);
            byte[] expected = Base64.getDecoder().decode(parts[3]);
            if (salt.length != 16 || expected.length != 32) return false;
            return MessageDigest.isEqual(expected, derive(raw, salt, work));
        } catch (IllegalArgumentException ex) { return false; }
    }
    public boolean needsUpgrade(String encoded) {
        return Integer.parseInt(encoded.split("\\$")[1]) < iterations;
    }
    private byte[] derive(char[] raw, byte[] salt, int work) {
        PBEKeySpec spec = new PBEKeySpec(raw, salt, work, 256);
        try { return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded(); }
        catch (java.security.GeneralSecurityException ex) { throw new IllegalStateException("密码处理不可用", ex); }
        finally { spec.clearPassword(); }
    }
}
