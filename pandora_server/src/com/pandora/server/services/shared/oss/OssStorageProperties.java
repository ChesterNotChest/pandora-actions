package com.pandora.server.services.shared.oss;

import org.springframework.beans.factory.InitializingBean;

import java.net.URI;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * 公共 OSS 存储的外部配置与合法性校验。
 *
 * <p>这里只负责“目标在哪里、如何取得临时凭证、请求预算多大”，不包含头像
 * 白名单、用户权限、数据库引用或清理策略。真实 Bucket、Region、Endpoint、
 * 角色名和凭证全部由部署环境注入；生产代码没有默认目标，也没有本地磁盘回退。
 */
public class OssStorageProperties implements InitializingBean {

    /** ECS 实例角色：由官方 credentials-java 经 IMDS 获取并刷新临时凭证。 */
    public static final String CREDENTIALS_MODE_ECS_RAM_ROLE = "ecs_ram_role";
    /** 开发用显式临时 STS 凭证；三项必须同时提供，不支持无 token 的长期密钥。 */
    public static final String CREDENTIALS_MODE_STS = "sts";

    /** OSS 单个 Object Key 的 UTF-8 字节上限。 */
    public static final int MAX_OBJECT_KEY_BYTES = 1023;
    /** 环境前缀规范化后的 UTF-8 字节上限。 */
    public static final int MAX_KEY_PREFIX_BYTES = 128;

    private static final Pattern REGION = Pattern.compile("[a-z0-9](?:[a-z0-9-]*[a-z0-9])?");
    private static final Pattern PREFIX_SEGMENT = Pattern.compile("[A-Za-z0-9][A-Za-z0-9._-]*");
    private static final Pattern IPV4 = Pattern.compile("\\d{1,3}(?:\\.\\d{1,3}){3}");

    private String bucket;
    private String region;
    private String keyPrefix;
    private String endpoint;
    private boolean useInternalEndpoint = true;
    private String credentialsMode;
    private String roleName;
    private String accessKeyId;
    private String accessKeySecret;
    private String securityToken;
    private long connectTimeoutMs = 3000;
    private long requestTimeoutMs = 10000;
    private long totalTimeoutMs = 30000;
    private int maxAttempts = 2;

    public String getBucket() {
        return bucket;
    }

    public void setBucket(String bucket) {
        this.bucket = bucket;
    }

    public String getRegion() {
        return region;
    }

    public void setRegion(String region) {
        this.region = region;
    }

    public String getKeyPrefix() {
        return keyPrefix;
    }

    public void setKeyPrefix(String keyPrefix) {
        this.keyPrefix = keyPrefix;
    }

    public String getEndpoint() {
        return endpoint;
    }

    public void setEndpoint(String endpoint) {
        this.endpoint = endpoint;
    }

    public boolean isUseInternalEndpoint() {
        return useInternalEndpoint;
    }

    public void setUseInternalEndpoint(boolean useInternalEndpoint) {
        this.useInternalEndpoint = useInternalEndpoint;
    }

    public String getCredentialsMode() {
        return credentialsMode;
    }

    public void setCredentialsMode(String credentialsMode) {
        this.credentialsMode = credentialsMode;
    }

    public String getRoleName() {
        return roleName;
    }

    public void setRoleName(String roleName) {
        this.roleName = roleName;
    }

    public String getAccessKeyId() {
        return accessKeyId;
    }

    public void setAccessKeyId(String accessKeyId) {
        this.accessKeyId = accessKeyId;
    }

    public String getAccessKeySecret() {
        return accessKeySecret;
    }

    public void setAccessKeySecret(String accessKeySecret) {
        this.accessKeySecret = accessKeySecret;
    }

    public String getSecurityToken() {
        return securityToken;
    }

    public void setSecurityToken(String securityToken) {
        this.securityToken = securityToken;
    }

    public long getConnectTimeoutMs() {
        return connectTimeoutMs;
    }

    public void setConnectTimeoutMs(long connectTimeoutMs) {
        this.connectTimeoutMs = connectTimeoutMs;
    }

    public long getRequestTimeoutMs() {
        return requestTimeoutMs;
    }

    public void setRequestTimeoutMs(long requestTimeoutMs) {
        this.requestTimeoutMs = requestTimeoutMs;
    }

    public long getTotalTimeoutMs() {
        return totalTimeoutMs;
    }

    public void setTotalTimeoutMs(long totalTimeoutMs) {
        this.totalTimeoutMs = totalTimeoutMs;
    }

    public int getMaxAttempts() {
        return maxAttempts;
    }

    public void setMaxAttempts(int maxAttempts) {
        this.maxAttempts = maxAttempts;
    }

    public boolean isEcsRamRole() {
        return CREDENTIALS_MODE_ECS_RAM_ROLE.equals(credentialsMode);
    }

    public boolean isSts() {
        return CREDENTIALS_MODE_STS.equals(credentialsMode);
    }

    /**
     * 解析实际服务 Endpoint。
     *
     * <p>显式 Endpoint 永远优先；为空时仅由 Region 与内网选项推导服务域名，
     * 不拼接 Bucket，也不在源码写任何真实部署目标。OSS Java SDK V1 要求
     * 调用方提供 Endpoint，因此这里承担该解析，Bucket 仍由 SDK 处理。
     */
    public String resolveEndpoint() {
        if (endpoint != null && !endpoint.isBlank()) {
            return endpoint;
        }
        String regionId = region;
        if (regionId.startsWith("oss-")) {
            regionId = regionId.substring("oss-".length());
        }
        return "https://oss-" + regionId
                + (useInternalEndpoint ? "-internal" : "")
                + ".aliyuncs.com";
    }

    @Override
    public void afterPropertiesSet() {
        validate();
    }

    /**
     * 校验所有必填项、跨字段关系和危险组合；由配置绑定与直接构造共同调用。
     */
    public void validate() {
        List<String> errors = new ArrayList<>();
        if (isBlank(bucket)) {
            errors.add("bucket is required");
        }
        if (isBlank(region)) {
            errors.add("region is required");
        } else {
            String regionId = region.startsWith("oss-") ? region.substring("oss-".length()) : region;
            if (!REGION.matcher(regionId).matches()) {
                errors.add("region must be a lowercase OSS region id");
            }
            region = regionId;
        }

        String normalizedPrefix = normalizePrefix(keyPrefix, errors);
        keyPrefix = normalizedPrefix;

        String normalizedEndpoint = normalizeEndpoint(endpoint, errors);
        endpoint = normalizedEndpoint;

        String mode = credentialsMode == null ? "" : credentialsMode.trim().toLowerCase(Locale.ROOT);
        credentialsMode = mode;
        if (!CREDENTIALS_MODE_ECS_RAM_ROLE.equals(mode) && !CREDENTIALS_MODE_STS.equals(mode)) {
            errors.add("credentials-mode must be explicitly ecs_ram_role or sts");
        }
        if (CREDENTIALS_MODE_STS.equals(mode)) {
            if (isBlank(accessKeyId) || isBlank(accessKeySecret) || isBlank(securityToken)) {
                errors.add("sts mode requires access-key-id, access-key-secret and security-token");
            }
            if (!isBlank(roleName)) {
                errors.add("role-name is only valid for ecs_ram_role");
            }
        } else if (CREDENTIALS_MODE_ECS_RAM_ROLE.equals(mode)) {
            if (!isBlank(accessKeyId) || !isBlank(accessKeySecret) || !isBlank(securityToken)) {
                errors.add("ecs_ram_role must not receive static STS credentials");
            }
        }

        if (connectTimeoutMs <= 0 || connectTimeoutMs > Integer.MAX_VALUE) {
            errors.add("connect-timeout-ms must be positive and fit in an int");
        }
        if (requestTimeoutMs <= 0 || requestTimeoutMs > Integer.MAX_VALUE) {
            errors.add("request-timeout-ms must be positive and fit in an int");
        }
        if (totalTimeoutMs <= 0 || totalTimeoutMs > Long.MAX_VALUE / 4) {
            errors.add("total-timeout-ms must be positive and bounded");
        }
        if (maxAttempts < 1) {
            errors.add("max-attempts must be at least 1");
        }
        if (requestTimeoutMs > totalTimeoutMs || connectTimeoutMs > totalTimeoutMs) {
            errors.add("total-timeout-ms must cover connect and request timeouts");
        }

        if (!errors.isEmpty()) {
            throw new IllegalArgumentException("Invalid pandora.oss configuration: "
                    + String.join("; ", errors));
        }
    }

    /**
     * 只接受当前环境前缀之下、且仍满足 OSS Key 基本安全约束的完整对象 Key。
     */
    public void requireManagedKey(String key) {
        validate();
        requireValidKey(key, "key");
        if (!key.startsWith(keyPrefix + "/")) {
            throw invalidKey("key is outside the configured environment prefix");
        }
    }

    /**
     * 只接受当前环境前缀之下、可用于分页枚举的前缀（允许以 {@code /} 结尾）。
     */
    public void requireManagedPrefix(String prefix) {
        validate();
        if (prefix == null || prefix.isEmpty()) {
            throw invalidKey("prefix is required");
        }
        if (utf8Length(prefix) > MAX_OBJECT_KEY_BYTES) {
            throw invalidKey("prefix exceeds the OSS key byte limit");
        }
        if (!prefix.startsWith(keyPrefix + "/")) {
            throw invalidKey("prefix is outside the configured environment prefix");
        }
        validatePathCharacters(prefix, true);
    }

    /**
     * 比较两个部署目标是否位于同一对象空间；仅段边界重叠才拒绝。
     */
    private static String normalizePrefix(String raw, List<String> errors) {
        if (raw == null || raw.isEmpty()) {
            errors.add("key-prefix is required");
            return raw;
        }
        String value = raw;
        while (value.startsWith("/")) {
            value = value.substring(1);
        }
        while (value.endsWith("/")) {
            value = value.substring(0, value.length() - 1);
        }
        if (value.isEmpty()) {
            errors.add("key-prefix must contain at least one path segment");
            return value;
        }
        if (utf8Length(value) > MAX_KEY_PREFIX_BYTES) {
            errors.add("key-prefix exceeds " + MAX_KEY_PREFIX_BYTES + " UTF-8 bytes");
        }
        String[] segments = value.split("/", -1);
        for (String segment : segments) {
            if (segment.isEmpty() || ".".equals(segment) || "..".equals(segment)
                    || !PREFIX_SEGMENT.matcher(segment).matches()) {
                errors.add("key-prefix must be ASCII path segments without empty, . or .. segments");
                break;
            }
        }
        return value;
    }

    private static String normalizeEndpoint(String raw, List<String> errors) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            URI uri = new URI(raw.trim());
            if (!"https".equalsIgnoreCase(uri.getScheme())) {
                errors.add("endpoint must use HTTPS");
            }
            if (uri.getHost() == null || uri.getHost().isBlank()) {
                errors.add("endpoint must contain a host");
            }
            if (uri.getUserInfo() != null) {
                errors.add("endpoint must not contain credentials");
            }
            if (uri.getRawQuery() != null) {
                errors.add("endpoint must not contain a query");
            }
            if (uri.getRawFragment() != null) {
                errors.add("endpoint must not contain a fragment");
            }
            String path = uri.getRawPath();
            if (path != null && !path.isEmpty() && !"/".equals(path)) {
                errors.add("endpoint must not contain an object path");
            }
            if (errors.isEmpty()) {
                return "https://" + uri.getHost()
                        + (uri.getPort() > 0 ? ":" + uri.getPort() : "");
            }
        } catch (URISyntaxException ex) {
            errors.add("endpoint is not a valid URI");
        }
        return raw;
    }

    private static void requireValidKey(String key, String field) {
        if (key == null || key.isEmpty()) {
            throw invalidKey(field + " is required");
        }
        if (utf8Length(key) > MAX_OBJECT_KEY_BYTES) {
            throw invalidKey(field + " exceeds the OSS key byte limit");
        }
        if (key.startsWith("/") || key.endsWith("/")) {
            throw invalidKey(field + " must be a relative object key");
        }
        validatePathCharacters(key, false);
    }

    private static void validatePathCharacters(String value, boolean allowTrailingSlash) {
        if (value.indexOf('\\') >= 0) {
            throw invalidKey("backslash is not allowed in managed keys");
        }
        for (int i = 0; i < value.length(); i++) {
            char ch = value.charAt(i);
            if (Character.isISOControl(ch) || ch == '\u007f') {
                throw invalidKey("control characters are not allowed in managed keys");
            }
        }
        String body = allowTrailingSlash && value.endsWith("/")
                ? value.substring(0, value.length() - 1)
                : value;
        if (body.isEmpty()) {
            throw invalidKey("managed path is empty");
        }
        for (String segment : body.split("/", -1)) {
            if (segment.isEmpty() || ".".equals(segment) || "..".equals(segment)) {
                throw invalidKey("managed keys must not contain empty, . or .. segments");
            }
        }
    }

    private static OssStorage.OssStorageException invalidKey(String message) {
        return new OssStorage.OssStorageException(
                OssStorage.OssStorageException.Reason.INVALID_KEY, "key", null, message);
    }

    static int utf8Length(String value) {
        return value.getBytes(StandardCharsets.UTF_8).length;
    }

    static boolean isIpOrLocalhost(String endpoint) {
        try {
            String host = URI.create(endpoint).getHost();
            return host != null && ("localhost".equalsIgnoreCase(host)
                    || IPV4.matcher(host).matches()
                    || host.contains(":"));
        } catch (IllegalArgumentException ex) {
            return false;
        }
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
