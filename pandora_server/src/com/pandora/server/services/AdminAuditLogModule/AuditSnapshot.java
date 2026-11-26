package com.pandora.server.services.AdminAuditLogModule;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * 系统日志的操作前/操作后 JSON 快照。
 *
 * <p>快照是一个有序的扁平 JSON 对象：键为业务字段名，值为短标量。它替代了旧的
 * 结构化详情列表，使管理端可以用统一的 JSON 树渲染一次操作的前后状态。
 *
 * <p>本类集中执行安全边界：
 * <ul>
 *   <li>键按“语义”拦截密码、凭据、token、身份证、会话与原始载荷；</li>
 *   <li>字符串值中的身份证号、手机号与邮箱统一脱敏；</li>
 *   <li>单值长度、条目数与整体字节数有上限，超限明确标记 truncated，不静默丢空。</li>
 * </ul>
 *
 * <p>快照只接受短标量，不接受对象图、集合或请求体；嵌套结构由调用方展开成
 * 有界计数/标识字段，避免把任意载荷写成“JSON 树”的深层节点。
 */
public final class AuditSnapshot {

    public static final int MAX_ENTRIES = 24;
    public static final int MAX_KEY_LENGTH = 48;
    public static final int MAX_VALUE_LENGTH = 200;
    public static final int MAX_BYTES = 8192;

    // 允许常见分组空格/短横线：6-8-4 的 18 位证件；国家码 + 空格/短横线的手机号。
    private static final Pattern ID_CARD = Pattern.compile(
            "(?<!\\d)\\d{6}[\\s-]?\\d{8}[\\s-]?\\d{3}[\\dXx](?!\\d)");
    private static final Pattern MOBILE = Pattern.compile(
            "(?<!\\d)(?:\\+?86[\\s-]?)?1[3-9](?:[\\s-]?\\d){9}(?!\\d)");
    private static final int MAX_EMAIL_LOCAL = 64;
    private static final int MAX_EMAIL_DOMAIN = 255;
    private static final int MAX_EMAIL_TLD = 63;
    private static final String MASK = "[已脱敏]";

    private static final Set<String> FORBIDDEN_KEYS = Set.of(
            "content", "body", "raw", "payload", "request", "response", "diff", "change",
            "before", "after", "password", "passwd", "secret", "token", "authorization",
            "cookie", "session", "idcard", "phone", "mobile", "email", "stack", "exception",
            "sql", "credential");

    private final LinkedHashMap<String, Object> values;
    private final boolean truncated;

    private AuditSnapshot(LinkedHashMap<String, Object> values, boolean truncated) {
        this.values = values;
        this.truncated = truncated;
    }

    /** 空快照，编码为 `{}`。创建操作的 before 与触发式操作的 after 使用它。 */
    public static AuditSnapshot empty() {
        return new AuditSnapshot(new LinkedHashMap<>(), false);
    }

    /** 从一条安全字段开始构造。 */
    public static AuditSnapshot of(String key, Object value) {
        return empty().put(key, value);
    }

    /**
     * 追加一条字段。不安全的键或非标量值会被跳过并标记截断，调用方无需自行清洗。
     */
    public AuditSnapshot put(String key, Object value) {
        if (values.size() >= MAX_ENTRIES) {
            return markTruncated();
        }
        String safeKey = safeKey(key);
        if (safeKey == null) {
            return markTruncated();
        }
        if (value == null) {
            // 可空业务字段（完成时间、生日等）没有值时不写空壳，也不构成“截断”。
            return this;
        }
        if (value instanceof String text && text.isBlank()) {
            return this;
        }
        Object safeValue = safeValue(value);
        if (safeValue == null) {
            // 非标量（对象图、集合、载荷）是越界输入，必须显式标记。
            return markTruncated();
        }
        LinkedHashMap<String, Object> next = new LinkedHashMap<>(values);
        boolean cut = false;
        if (safeValue instanceof String text) {
            int codePoints = text.codePointCount(0, text.length());
            if (codePoints > MAX_VALUE_LENGTH) {
                int end = text.offsetByCodePoints(0, MAX_VALUE_LENGTH - 1);
                safeValue = text.substring(0, end) + "…";
                cut = true;
            }
        }
        next.put(safeKey, safeValue);
        return new AuditSnapshot(next, truncated || cut);
    }

    /** 当字段名在快照中重复时，保留第一次出现的值，避免后续覆盖掩盖原始事实。 */
    public AuditSnapshot putIfAbsent(String key, Object value) {
        String safeKey = safeKey(key);
        if (safeKey == null) {
            return markTruncated();
        }
        if (values.containsKey(safeKey)) {
            return this;
        }
        return put(key, value);
    }

    /** 显式标记发生过截断，例如调用方主动省略了超长列表。 */
    public AuditSnapshot markTruncated() {
        return new AuditSnapshot(values, true);
    }

    public Map<String, Object> values() {
        return java.util.Collections.unmodifiableMap(values);
    }

    public boolean truncated() {
        return truncated;
    }

    public boolean isEmpty() {
        return values.isEmpty();
    }

    private static String safeKey(String raw) {
        if (raw == null) {
            return null;
        }
        String trimmed = raw.strip();
        if (trimmed.isEmpty()) {
            return null;
        }
        String compact = trimmed.toLowerCase(Locale.ROOT).replace("_", "").replace("-", "");
        if (FORBIDDEN_KEYS.contains(compact)) {
            return null;
        }
        if (compact.contains("password") || compact.contains("passwd")
                || compact.contains("idcard") || compact.contains("token")
                || compact.contains("secret") || compact.contains("authorization")
                || compact.contains("cookie") || compact.contains("session")
                || compact.contains("credential")) {
            return null;
        }
        int codePoints = trimmed.codePointCount(0, trimmed.length());
        if (codePoints <= MAX_KEY_LENGTH) {
            return trimmed;
        }
        int end = trimmed.offsetByCodePoints(0, MAX_KEY_LENGTH);
        return trimmed.substring(0, end);
    }

    /**
     * 只接受标量。对象图、集合与请求载荷不得经 {@code String.valueOf} 落表；
     * 空字符串按“无值”处理，避免快照里出现无意义的空壳字段。
     */
    private static Object safeValue(Object raw) {
        if (raw == null) {
            return null;
        }
        if (raw instanceof Number || raw instanceof Boolean) {
            return raw;
        }
        if (!(raw instanceof String text)) {
            return null;
        }
        if (text.isBlank()) {
            return null;
        }
        text = ID_CARD.matcher(text).replaceAll(MASK);
        text = MOBILE.matcher(text).replaceAll(MASK);
        text = maskEmails(text);
        return text;
    }

    /**
     * 线性邮箱脱敏。
     *
     * <p>不使用无界 {@code .+@.+} 正则：在长文本且没有 {@code @} 时，每个起点回退会
     * 退化为平方级。这里从每个 {@code @} 向左/右最多检查局部段和域名上限。
     */
    private static String maskEmails(String text) {
        int length = text.length();
        StringBuilder out = new StringBuilder(length);
        int index = 0;
        while (index < length) {
            int at = text.indexOf('@', index);
            if (at < 0) {
                out.append(text, index, length);
                break;
            }
            int start = at;
            int localSteps = 0;
            while (start > 0 && localSteps < MAX_EMAIL_LOCAL
                    && isEmailLocal(text.charAt(start - 1))) {
                start--;
                localSteps++;
            }
            boolean leftBounded = start >= index
                    && (start == 0 || !isEmailLocal(text.charAt(start - 1)));
            int end = at + 1;
            int domainSteps = 0;
            while (end < length && domainSteps < MAX_EMAIL_DOMAIN
                    && isEmailDomain(text.charAt(end))) {
                end++;
                domainSteps++;
            }
            // 域名后的句点/短横线不属于 TLD，留给后续文本，不能因此丢掉整个邮箱。
            int domainEnd = end;
            while (domainEnd > at + 1
                    && (text.charAt(domainEnd - 1) == '.' || text.charAt(domainEnd - 1) == '-')) {
                domainEnd--;
            }
            boolean domainBounded = end >= length || !isEmailDomain(text.charAt(end));
            boolean valid = leftBounded && domainBounded && start < at
                    && validEmailDomain(text, at + 1, domainEnd);
            if (valid) {
                out.append(text, index, start).append(MASK);
                index = domainEnd;
            } else {
                out.append(text, index, at + 1);
                index = at + 1;
            }
        }
        return out.toString();
    }

    private static boolean validEmailDomain(String text, int start, int end) {
        if (end <= start) {
            return false;
        }
        // 只在本域名 [start,end) 内逆向找 dot；无 dot 的长前缀不能被每个 @ 重扫。
        int dot = -1;
        for (int i = end - 1; i >= start; i--) {
            if (text.charAt(i) == '.') {
                dot = i;
                break;
            }
        }
        if (dot <= start || dot >= end - 1) {
            return false;
        }
        int tldLength = end - dot - 1;
        if (tldLength < 2 || tldLength > MAX_EMAIL_TLD) {
            return false;
        }
        for (int i = dot + 1; i < end; i++) {
            char c = text.charAt(i);
            if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))) {
                return false;
            }
        }
        return true;
    }

    private static boolean isEmailLocal(char c) {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
                || (c >= '0' && c <= '9') || c == '.' || c == '_'
                || c == '%' || c == '+' || c == '-';
    }

    private static boolean isEmailDomain(char c) {
        return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
                || (c >= '0' && c <= '9') || c == '.' || c == '-';
    }

    /** 供测试与编码器使用的有序键列表。 */
    public List<String> keys() {
        return new ArrayList<>(values.keySet());
    }
}
