package com.pandora.server.services.UserModule;



import com.pandora.server.services.shared.BusinessException;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;

/**
 * 口令的生成与准入规则。
 *
 * <p>只有一个地方定义「什么样的口令可以被接受」和「新口令长什么样」。
 * 建立人员、管理员重置、本人改密三条路径共用它，规则不会各自漂移。
 *
 * <h2>长度上限是硬约束，不是风格问题</h2>
 *
 * <p>BCrypt <b>只取前 72 字节</b>参与运算。超过的部分被静默丢弃 ——
 * 于是一个 100 字符的口令和它的前 72 字节在存储里是同一个东西。故上限
 * 按 <b>UTF-8 字节</b>算（中文一个字占 3 字节），而不是按字符数算。
 */
public final class PasswordPolicy {

    private PasswordPolicy() {
        // 规则集合，不实例化。
    }

    /** 口令最短长度，沿用 String.length 的 UTF-16 代码单元口径。 */
    public static final int MIN_LENGTH = 8;

    /** 口令最长长度，按 UTF-8 字节计 —— BCrypt 的有效输入上限。 */
    public static final int MAX_BYTES = 72;

    /** 初始口令长度，按字符计。 */
    private static final int INITIAL_LENGTH = 12;

    /**
     * 初始口令的字符表。
     *
     * <p>去掉了 {@code 0 O o 1 l I} 一类形近字符：初始口令是**人工抄送**的
     * （管理员念给新同事、或贴进临时消息），抄错一个字符就要走一趟重置。
     */
    private static final char[] ALPHABET =
            "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^&*-_".toCharArray();

    private static final SecureRandom RANDOM = new SecureRandom();

    /**
     * 生成一个初始口令。
     *
     * <p>由系统生成、不由建立者指定 —— 这是规格明写的：请求里带的密码值
     * 一律不采用。生成后只在本次响应里交付一次。
     */
    public static String generateInitial() {
        StringBuilder builder = new StringBuilder(INITIAL_LENGTH);
        for (int i = 0; i < INITIAL_LENGTH; i++) {
            builder.append(ALPHABET[RANDOM.nextInt(ALPHABET.length)]);
        }
        return builder.toString();
    }

    /**
     * 校验一个新口令是否可以接受，不可以则抛出。
     *
     * @param rawPassword 明文新口令
     * @throws BusinessException {@code VALIDATION_FAILED}，字段名为 {@code newPassword}
     */
    public static void requireAcceptable(String rawPassword) {
        if (rawPassword == null || rawPassword.isBlank()) {
            throw BusinessException.invalid("newPassword", "新密码不能为空");
        }
        if (rawPassword.length() < MIN_LENGTH) {
            throw BusinessException.invalid("newPassword", "新密码至少 " + MIN_LENGTH + " 个字符");
        }
        if (rawPassword.getBytes(StandardCharsets.UTF_8).length > MAX_BYTES) {
            throw BusinessException.invalid("newPassword", "新密码过长");
        }
    }
}
