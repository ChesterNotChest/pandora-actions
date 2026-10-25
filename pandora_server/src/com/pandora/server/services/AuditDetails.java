package com.pandora.server.services;

import com.pandora.server.requests.AuditDetail;
import com.pandora.server.schema.AuditRelatedType;
import com.pandora.server.schema.AuditTargetType;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * 系统日志详情的集中构造与安全边界。
 *
 * <p>详情是有序的短键值列表，不是请求体、对象图或自由文本。每个动作只能在调用点
 * 放入已经加载、已经解释过的短业务事实；本类负责最终的长度、条目数和敏感字段校验。
 * 超过上限的值会截短并置 truncated，不会静默变成空壳。
 *
 * <p>敏感字段按“键”而不是按业务模块拦截：只要键表示密码、凭据、证件、电话、邮箱、
 * 原始请求/响应或前后差异，就不写入。值中若出现完整证件号、手机号或邮箱，也统一
 * 替换为脱敏标记，避免业务摘要顺手带出个人信息。
 *
 * <p>值类型严格限定为 {@link String}、{@link Number}、{@link Boolean}；集合、对象图
 * 与请求载荷不会被 {@code String.valueOf} 自动转换。{@code contentSummary} 另有
 * 80 字符上限，正文摘要不会以通用 120 字符长值整段落表。
 */
public final class AuditDetails {

    public static final int MAX_ENTRIES = 12;
    public static final int MAX_KEY_LENGTH = 40;
    public static final int MAX_VALUE_LENGTH = 120;
    /** 内容摘要键使用更短的 80 字符上限；正文不得以通用长值形式落表。 */
    public static final int MAX_SUMMARY_LENGTH = 80;

    // 允许常见分组空格/短横线：6-8-4 的 18 位证件；国家码 + 空格/短横线的手机号。
    private static final Pattern ID_CARD = Pattern.compile(
            "(?<!\\d)\\d{6}[\\s-]?\\d{8}[\\s-]?\\d{3}[\\dXx](?!\\d)");
    private static final Pattern MOBILE = Pattern.compile(
            "(?<!\\d)(?:\\+?86[\\s-]?)?1[3-9](?:[\\s-]?\\d){9}(?!\\d)");
    private static final int MAX_EMAIL_LOCAL = 64;
    private static final int MAX_EMAIL_DOMAIN = 255;
    /** 合法 DNS 单 label 上限；域名总长已由 255 上限约束，脱敏不另加更窄限制。 */
    private static final int MAX_EMAIL_TLD = 63;
    private static final String MASK = "[已脱敏]";

    private static final Set<String> FORBIDDEN_KEYS = Set.of(
            "content", "body", "raw", "payload", "request", "response", "before", "after",
            "diff", "change", "password", "passwd", "secret", "token", "authorization",
            "cookie", "session", "idcard", "phone", "mobile", "email", "stack", "exception",
            "sql", "credential");

    private final List<AuditDetail> entries;
    private final boolean truncated;

    private AuditDetails(List<AuditDetail> entries, boolean truncated) {
        this.entries = List.copyOf(entries);
        this.truncated = truncated;
    }

    /** 空详情；写入前仍会由记录器补上目标类型基线。 */
    public static AuditDetails empty() {
        return new AuditDetails(List.of(), false);
    }

    /** 从一条安全详情开始构造。 */
    public static AuditDetails of(String key, Object value) {
        return empty().add(key, value);
    }

    /**
     * 追加一条详情。键或值不安全时跳过并标记截断，调用方不需要自己清洗。
     *
     * <p>返回值是不可变对象；每次追加都产生一份新列表，便于在事务里安全复用。
     */
    public AuditDetails add(String key, Object value) {
        if (entries.size() >= MAX_ENTRIES) {
            return markTruncated();
        }
        String safeKey = safeKey(key);
        if (safeKey == null) {
            return markTruncated();
        }
        Object safeValue = safeValue(value);
        if (safeValue == null) {
            return markTruncated();
        }
        List<AuditDetail> next = new ArrayList<>(entries);
        boolean cut = key.strip().codePointCount(0, key.strip().length()) > MAX_KEY_LENGTH;
        int maxValueLength = "contentSummary".equals(safeKey)
                ? MAX_SUMMARY_LENGTH : MAX_VALUE_LENGTH;
        if (safeValue instanceof String text) {
            int codePoints = text.codePointCount(0, text.length());
            if (codePoints > maxValueLength) {
                int end = text.offsetByCodePoints(0, maxValueLength - 1);
                safeValue = text.substring(0, end) + "…";
                cut = true;
            }
        }
        next.add(new AuditDetail(safeKey, safeValue, cut));
        return new AuditDetails(next, truncated || cut);
    }

    /**
     * 只保留给定键的条目；被丢弃的条目使整体 marked truncated。
     *
     * <p>失败路径用它在不覆盖原错误的前提下收紧到动作正向白名单；正常成功路径的
     * 未知键应由中央策略直接拒绝，而不是静默过滤。
     */
    public AuditDetails retain(Set<String> allowedKeys) {
        List<AuditDetail> kept = new ArrayList<>(entries.size());
        boolean dropped = false;
        for (AuditDetail entry : entries) {
            if (allowedKeys.contains(entry.key())) {
                kept.add(entry);
            } else {
                dropped = true;
            }
        }
        return new AuditDetails(kept, truncated || dropped);
    }

    /** 显式标记发生过截断，例如调用方主动省略了超长列表。 */
    public AuditDetails markTruncated() {
        return new AuditDetails(entries, true);
    }

    /**
     * 在详情前补目标类型基线，保证纯关系动作也至少有一条可解释内容。
     *
     * <p>目标/关联标识本身已经在记录列中，这里只放类型名，避免重复保存标识。
     */
    public AuditDetails withBaseline(AuditTargetType targetType, AuditRelatedType relatedType) {
        List<AuditDetail> next = new ArrayList<>(MAX_ENTRIES);
        next.add(new AuditDetail("targetType", targetType.name(), false));
        if (relatedType != null && next.size() < MAX_ENTRIES) {
            next.add(new AuditDetail("relatedType", relatedType.name(), false));
        }
        boolean cut = truncated;
        for (AuditDetail entry : entries) {
            if (next.size() >= MAX_ENTRIES) {
                cut = true;
                break;
            }
            // 保留原始 entry 的 truncated 标记；重新 add 会把“80 字+省略号”误判为未截断。
            next.add(entry);
            cut = cut || entry.truncated();
        }
        return new AuditDetails(next, cut);
    }

    public List<AuditDetail> entries() {
        return entries;
    }

    public boolean truncated() {
        return truncated;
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
                || (compact.contains("credential") && !compact.equals("credentialreset"))) {
            return null;
        }
        int codePoints = trimmed.codePointCount(0, trimmed.length());
        if (codePoints <= MAX_KEY_LENGTH) {
            return trimmed;
        }
        int end = trimmed.offsetByCodePoints(0, MAX_KEY_LENGTH);
        return trimmed.substring(0, end);
    }

    private static Object safeValue(Object raw) {
        if (raw == null) {
            return null;
        }
        if (raw instanceof Number || raw instanceof Boolean) {
            return raw;
        }
        if (!(raw instanceof String text)) {
            // 已审边界只允许标量；对象图、集合与请求载荷不得经 String.valueOf 落表。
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
     * <p>不使用无界 {@code .+@.+} 正则：在 100 万字符且没有 {@code @} 的标签/摘要上，
     * 每个起点回退会退化为平方级。这里从每个 {@code @} 向左/右最多检查局部段和域名
     * 上限，正常邮箱一次性替换，长无 @ 文本只做一次 indexOf 扫描。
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
}
