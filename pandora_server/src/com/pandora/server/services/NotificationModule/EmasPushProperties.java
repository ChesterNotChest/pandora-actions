package com.pandora.server.services.NotificationModule;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * EMAS PushV2 配置绑定（`pandora.push.emas.*`）。
 *
 * <p>只承载<b>静态</b>配置，没有 AccessKey ID/Secret/SecurityToken 字段：凭证由 ECS 实例
 * RAM 角色提供（最小权限 `mpush:PushV2`），任何回退到长期 AK 的写法都不在此绑定内。
 * 真实 AppKey、角色名与 Endpoint 由部署环境注入，不写版本库。
 */
@ConfigurationProperties(prefix = "pandora.push.emas")
public class EmasPushProperties {

    /** 是否启用服务端推送；false 时装配 Noop 端口，不获取凭证、不发起请求。 */
    private boolean enabled = false;

    /** PushV2 的 Android 厂商通道测试通知。 */
    private boolean testMessage;

    /** vivo 审批类事项模板 ID；空值表示保留原 PushV2 请求。 */
    private String approvalTemplateId = "";

    /** vivo 告知类消息模板 ID；空值表示保留原 PushV2 请求。 */
    private String noticeTemplateId = "";

    /** EMAS 应用 AppKey（服务端 PushV2 的 `appKey`，数值型字符串）。 */
    private String appKey = "";

    /** 固定为 `ecs_ram_role`；只作显式声明，实现不接受静态 AK 模式。 */
    private String credentialMode = "ecs_ram_role";

    /** ECS 实例 RAM 角色名；默认使用项目部署的 PandoraEcs。 */
    private String roleName = "PandoraEcs";

    /** PushV2 Endpoint。 */
    private String endpoint = "cloudpush.aliyuncs.com";

    /** PushV2 region。 */
    private String regionId = "cn-hangzhou";

    private int connectTimeoutMs = 3000;
    private int requestTimeoutMs = 5000;

    public boolean isEnabled() {
        return enabled;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
    }

    public boolean isTestMessage() {
        return testMessage;
    }

    public void setTestMessage(boolean testMessage) {
        this.testMessage = testMessage;
    }

    public String getApprovalTemplateId() {
        return approvalTemplateId;
    }

    public void setApprovalTemplateId(String approvalTemplateId) {
        this.approvalTemplateId = approvalTemplateId;
    }

    public String getNoticeTemplateId() {
        return noticeTemplateId;
    }

    public void setNoticeTemplateId(String noticeTemplateId) {
        this.noticeTemplateId = noticeTemplateId;
    }

    public String getAppKey() {
        return appKey;
    }

    public void setAppKey(String appKey) {
        this.appKey = appKey;
    }

    public String getCredentialMode() {
        return credentialMode;
    }

    public void setCredentialMode(String credentialMode) {
        this.credentialMode = credentialMode;
    }

    public String getRoleName() {
        return roleName;
    }

    public void setRoleName(String roleName) {
        this.roleName = roleName;
    }

    public String getEndpoint() {
        return endpoint;
    }

    public void setEndpoint(String endpoint) {
        this.endpoint = endpoint;
    }

    public String getRegionId() {
        return regionId;
    }

    public void setRegionId(String regionId) {
        this.regionId = regionId;
    }

    public int getConnectTimeoutMs() {
        return connectTimeoutMs;
    }

    public void setConnectTimeoutMs(int connectTimeoutMs) {
        this.connectTimeoutMs = connectTimeoutMs;
    }

    public int getRequestTimeoutMs() {
        return requestTimeoutMs;
    }

    public void setRequestTimeoutMs(int requestTimeoutMs) {
        this.requestTimeoutMs = requestTimeoutMs;
    }

    /** 解析后的 `appKey`（PushV2 请求要求 Long）。 */
    public long appKeyValue() {
        return Long.parseLong(requireStatic().appKey.trim());
    }

    /**
     * 校验确定性静态配置：启用后缺少 AppKey/角色名/Endpoint/地域必须启动失败。
     *
     * <p>凭证可用性（元数据服务/角色权限）属于运行时事实，不在这里校验，避免网络抖动
     * 阻止启动；运行时失败按 best-effort 记录并丢弃提示。
     */
    public EmasPushProperties requireStatic() {
        if (!"ecs_ram_role".equalsIgnoreCase(credentialMode == null ? "" : credentialMode.trim())) {
            throw new IllegalStateException(
                    "pandora.push.emas.credential-mode 只支持 ecs_ram_role，不接受静态 AccessKey");
        }
        require(appKey, "pandora.push.emas.app-key");
        require(roleName, "pandora.push.emas.role-name");
        require(endpoint, "pandora.push.emas.endpoint");
        require(regionId, "pandora.push.emas.region-id");
        try {
            Long.parseLong(appKey.trim());
        } catch (NumberFormatException invalid) {
            throw new IllegalStateException("pandora.push.emas.app-key 必须是数值型 AppKey");
        }
        return this;
    }

    private static void require(String value, String key) {
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("启用 EMAS 推送时缺少必填配置 " + key);
        }
    }
}
