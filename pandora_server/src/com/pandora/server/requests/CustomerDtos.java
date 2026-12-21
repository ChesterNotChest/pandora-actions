package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonSetter;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.LiaisonStatus;
import com.pandora.server.schema.CustomerType;
import io.swagger.v3.oas.annotations.media.Schema;
import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonGenerator;
import tools.jackson.databind.SerializationContext;
import tools.jackson.databind.ValueSerializer;
import tools.jackson.databind.annotation.JsonSerialize;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 客户资料与客户授权的请求/响应形状。
 *
 * <p>客户详情刻意用 Map 组装：六个可见组是“键存在/不存在”的权限事实，
 * 不能用 null 或 0 占位代替隐藏。组内字段若有权但未填写，仍保留 null。
 *
 * <p>每个新 DTO 都用 {@link Schema#name()} 固定契约名，避免与既有 UserDtos 等
 * 同名 schema 合并；不重命名旧模块来给新模块让路。
 */
public final class CustomerDtos {

    private CustomerDtos() {
    }

    /** 创建客户；customerType 用字符串接收后在服务层做严格枚举校验。 */
    @Schema(name = "CustomerCreateRequest")
    public record CreateRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 128,
                    description = "trim 后必填，最多 128 个 Unicode 码点")
            String name,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    implementation = CustomerType.class,
                    description = "ENTERPRISE 或 PERSONAL")
            String customerType,
            @Schema(maxLength = 64) String contactName,
            @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$",
                    description = "trim 后可空；非空必须为 11 位中国大陆手机号")
            String contactPhone,
            @Schema(maxLength = 512) String address,
            @Schema(maxLength = 2000) String notes,
            @Schema(nullable = true, description = "会员到期日；DATE 日历日，null 表示非会员")
            LocalDate membershipExpiresOn,
            @Schema(nullable = true, pattern = "^(0|[1-9][0-9]{0,15})(\\.[0-9]{1,2})?$",
                    description = "权益已返金额；非负十进制字符串，最多 16 位整数和 2 位小数")
            String benefitsReturnedAmount,
            @Schema(minimum = "0", nullable = true,
                    description = "活动参与次数；缺省为 0")
            Integer activityParticipationCount,
            @Schema(minimum = "0", nullable = true,
                    description = "未中奖次数；缺省为 0")
            Integer noWinCount) {

        /** 兼容仅维护基础资料的原调用方；新字段按缺省值创建。 */
        public CreateRequest(String name, String customerType, String contactName,
                             String contactPhone, String address, String notes) {
            this(name, customerType, contactName, contactPhone, address, notes,
                    null, null, null, null);
        }
    }

    /**
     * PATCH 的允许字段。setter 是出现事实的来源：未出现的字段不改，
     * 显式 null 与空白文本按 D1 清空可选值，name/type 的 null 在服务层拒绝。
     */
    @Schema(name = "CustomerUpdateRequest")
    public static final class UpdateRequest {
        private String name;
        private String customerType;
        private String contactName;
        private String contactPhone;
        private String address;
        private String notes;
        private LocalDate membershipExpiresOn;
        private String benefitsReturnedAmount;
        private Integer activityParticipationCount;
        private Integer noWinCount;
        private boolean namePresent;
        private boolean customerTypePresent;
        private boolean contactNamePresent;
        private boolean contactPhonePresent;
        private boolean addressPresent;
        private boolean notesPresent;
        private boolean membershipExpiresOnPresent;
        private boolean benefitsReturnedAmountPresent;
        private boolean activityParticipationCountPresent;
        private boolean noWinCountPresent;

        @Schema(maxLength = 128, description = "缺省保持；显式 null 拒绝")
        public String getName() { return name; }

        @Schema(implementation = CustomerType.class,
                description = "缺省保持；显式 null 拒绝")
        public String getCustomerType() { return customerType; }

        @Schema(maxLength = 64, description = "缺省保持；空白文本清空为 null")
        public String getContactName() { return contactName; }

        @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$",
                description = "缺省保持；空白文本清空为 null")
        public String getContactPhone() { return contactPhone; }

        @Schema(maxLength = 512, description = "缺省保持；空白文本清空为 null")
        public String getAddress() { return address; }

        @Schema(maxLength = 2000, description = "缺省保持；空白文本清空为 null")
        public String getNotes() { return notes; }

        @Schema(nullable = true, description = "缺省保持；显式 null 清空为无到期日")
        public LocalDate getMembershipExpiresOn() { return membershipExpiresOn; }

        @Schema(nullable = true, pattern = "^(0|[1-9][0-9]{0,15})(\\.[0-9]{1,2})?$",
                description = "缺省保持；显式 null 清空；非负十进制字符串")
        public String getBenefitsReturnedAmount() { return benefitsReturnedAmount; }

        @Schema(minimum = "0", nullable = true, description = "缺省保持；不得为负")
        public Integer getActivityParticipationCount() { return activityParticipationCount; }

        @Schema(minimum = "0", nullable = true, description = "缺省保持；不得为负")
        public Integer getNoWinCount() { return noWinCount; }

        @Schema(hidden = true)
        public boolean hasName() { return namePresent; }

        @Schema(hidden = true)
        public boolean hasCustomerType() { return customerTypePresent; }

        @Schema(hidden = true)
        public boolean hasContactName() { return contactNamePresent; }

        @Schema(hidden = true)
        public boolean hasContactPhone() { return contactPhonePresent; }

        @Schema(hidden = true)
        public boolean hasAddress() { return addressPresent; }

        @Schema(hidden = true)
        public boolean hasNotes() { return notesPresent; }

        @Schema(hidden = true)
        public boolean hasMembershipExpiresOn() { return membershipExpiresOnPresent; }

        @Schema(hidden = true)
        public boolean hasBenefitsReturnedAmount() { return benefitsReturnedAmountPresent; }

        @Schema(hidden = true)
        public boolean hasActivityParticipationCount() {
            return activityParticipationCountPresent;
        }

        @Schema(hidden = true)
        public boolean hasNoWinCount() { return noWinCountPresent; }

        @JsonSetter("name")
        public void setName(String value) { name = value; namePresent = true; }

        @JsonSetter("customerType")
        public void setCustomerType(String value) { customerType = value; customerTypePresent = true; }

        @JsonSetter("contactName")
        public void setContactName(String value) { contactName = value; contactNamePresent = true; }

        @JsonSetter("contactPhone")
        public void setContactPhone(String value) { contactPhone = value; contactPhonePresent = true; }

        @JsonSetter("address")
        public void setAddress(String value) { address = value; addressPresent = true; }

        @JsonSetter("notes")
        public void setNotes(String value) { notes = value; notesPresent = true; }

        @JsonSetter("membershipExpiresOn")
        public void setMembershipExpiresOn(LocalDate value) {
            membershipExpiresOn = value;
            membershipExpiresOnPresent = true;
        }

        @JsonSetter("benefitsReturnedAmount")
        public void setBenefitsReturnedAmount(String value) {
            benefitsReturnedAmount = value;
            benefitsReturnedAmountPresent = true;
        }

        @JsonSetter("activityParticipationCount")
        public void setActivityParticipationCount(Integer value) {
            activityParticipationCount = value;
            activityParticipationCountPresent = true;
        }

        @JsonSetter("noWinCount")
        public void setNoWinCount(Integer value) {
            noWinCount = value;
            noWinCountPresent = true;
        }
    }

    @Schema(name = "CustomerSummary")
    public record Summary(long id, String name, CustomerType customerType) {
    }

    /**
     * 目录分组位置：key 为 A–Z 或 #，count 为可见且名称命中的组内条数，
     * firstOffset 为该组首条在同一过滤集合中的从 0 起全局下标（不含组头）。
     */
    @Schema(name = "CustomerDirectorySection")
    public record DirectorySection(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "A–Z 或 #")
            String key,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, minimum = "1")
            long count,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, minimum = "0",
                    description = "组内首条的全局从 0 起下标")
            long firstOffset) {
    }

    /** 客户目录视图：非空分组位置 + 标准分页明细。 */
    @Schema(name = "CustomerDirectoryView")
    public record DirectoryView(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
            java.util.List<DirectorySection> sections,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
            PageResult<Detail> result) {
    }

    /**
     * 客户详情的类型化外壳。
     *
     * <p>运行时仍由 {@link CustomerOperations} 按授权事实组装键集合，序列化器原样写出
     * 这些键：无权组不出现键，有权但未填写的 address/notes 保留 JSON null。显式 getter
     * 只用于 springdoc 生成 CustomerDetail 的具名属性，避免把契约退化成自由 Map。
     */
    @Schema(name = "CustomerDetail")
    @JsonSerialize(using = Detail.Serializer.class)
    public static final class Detail {
        private final Map<String, Object> values;

        private Detail(Map<String, Object> values) {
            this.values = Collections.unmodifiableMap(new LinkedHashMap<>(values));
        }

        public static Detail of(Map<String, Object> values) {
            return new Detail(values == null ? Map.of() : values);
        }

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
        public long getId() {
            Object value = values.get("id");
            return value instanceof Number number ? number.longValue() : 0L;
        }

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
        public String getName() {
            return (String) values.get("name");
        }

        @Schema(requiredMode = Schema.RequiredMode.REQUIRED)
        public CustomerType getCustomerType() {
            return (CustomerType) values.get("customerType");
        }

        @Schema(nullable = true, description = "无关系或未授权时整个键不存在")
        public Contact getContact() {
            return (Contact) values.get("contact");
        }

        @Schema(nullable = true, description = "无关系或未授权时整个键不存在；有权但未填为 null")
        public String getAddress() {
            return (String) values.get("address");
        }

        @Schema(nullable = true, description = "无关系或未授权时整个键不存在；有权但未填为 null")
        public String getNotes() {
            return (String) values.get("notes");
        }

        @Schema(nullable = true, description = "无 canViewMembership 时整个键不存在")
        public LocalDate getMembershipExpiresOn() {
            return (LocalDate) values.get("membershipExpiresOn");
        }

        @Schema(nullable = true, type = "string",
                description = "无 canViewMembership 时整个键不存在；否则为十进制字符串或 null")
        public String getBenefitsReturnedAmount() {
            return (String) values.get("benefitsReturnedAmount");
        }

        @Schema(nullable = true,
                description = "无 canViewActivityParticipationCount 时整个键不存在")
        public Integer getActivityParticipationCount() {
            return (Integer) values.get("activityParticipationCount");
        }

        @Schema(nullable = true, description = "无 canViewNoWinCount 时整个键不存在")
        public Integer getNoWinCount() {
            return (Integer) values.get("noWinCount");
        }

        @Schema(accessMode = Schema.AccessMode.READ_ONLY, nullable = true,
                description = "导入来源下单时间，UTC 毫秒")
        public Long getSourceOrderAt() {
            return (Long) values.get("sourceOrderAt");
        }

        /** 只写调用方实际放入的键；值为 null 的已授权字段照常写出。 */
        public static final class Serializer extends ValueSerializer<Detail> {
            @Override
            public void serialize(Detail detail, JsonGenerator generator,
                                  SerializationContext context) throws JacksonException {
                generator.writeStartObject();
                for (Map.Entry<String, Object> entry : detail.values.entrySet()) {
                    context.defaultSerializeProperty(entry.getKey(), entry.getValue(), generator);
                }
                generator.writeEndObject();
            }
        }
    }

    @Schema(name = "CustomerContact")
    public record Contact(@Schema(maxLength = 64) String contactName,
                          @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$")
                          String contactPhone) {
    }

    /** 对接记录响应；authorName 是读取时投影，不是持久化快照。 */
    @Schema(name = "CustomerLiaison")
    public record LiaisonItem(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED) long id,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "记录所属客户")
            long customerId,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "书写人用户标识")
            long authorUserId,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 64,
                    description = "当前书写人姓名；未设置或空白时回退为用户ID")
            String authorName,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "UTC 毫秒，响应固定带 Z 和 3 位小数")
            Instant liaisonAt,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 4000,
                    description = "完整正文；不截断、不按 HTML 渲染")
            String content,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "PENDING/APPROVED/REJECTED")
            LiaisonStatus status,
            @Schema(description = "审核人；PENDING 与历史行可为空")
            Long reviewerUserId,
            @Schema(description = "审核完成时刻；不是 liaisonAt")
            Instant reviewedAt,
            @JsonInclude(JsonInclude.Include.NON_NULL)
            @Schema(maxLength = 2000, description = "可选审核理由；空值省略键")
            String reviewComment,
            @JsonInclude(JsonInclude.Include.NON_NULL)
            @Schema(description = "可见分页从 0 起页码；仅请求 positionSize 时返回",
                    nullable = true)
            Integer positionPage,
            @JsonInclude(JsonInclude.Include.NON_NULL)
            @Schema(description = "目标在所在页内从 0 起下标；仅请求 positionSize 时返回",
                    nullable = true)
            Integer positionIndex) {

        /** 不请求位置时保持旧响应形状。 */
        public LiaisonItem(long id, long customerId, long authorUserId, String authorName,
                           Instant liaisonAt, String content, LiaisonStatus status,
                           Long reviewerUserId, Instant reviewedAt, String reviewComment) {
            this(id, customerId, authorUserId, authorName, liaisonAt, content, status,
                    reviewerUserId, reviewedAt, reviewComment, null, null);
        }
    }

    /** 创始人审核请求：只接受决定与可选理由。 */
    @Schema(name = "CustomerLiaisonReviewRequest")
    public record CustomerLiaisonReviewRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "ACCEPT 或 REJECT")
            ReviewDecision decision,
            @Schema(maxLength = 2000, description = "trim 后空存 NULL，最多 2000 码点")
            String reviewComment) {
    }

    /** 新增客户对接记录；作者来自认证身份，不接受客户端指定 author/id 字段。 */
    @Schema(name = "CustomerLiaisonCreateRequest")
    public record CustomerLiaisonCreateRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "业务对接时刻，UTC 毫秒，带 Z 的 ISO 日期时间")
            Instant liaisonAt,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 4000,
                    description = "trim 后必填，最多 4000 个 Unicode 码点")
            String content) {
    }

    /**
     * 编辑已存在客户授权的请求体（三态收回时间）。
     *
     * <p>六项 bool 缺省/NULL 都按 false 整单替换；{@code revokeAt} 用出现事实表达
     * 三态：缺键=保持原值、显式 {@code null}=清空为长期有效、非空=设置。
     * {@code revokeAtPresent} 只表示键是否出现，不进入契约。
     */
    @Schema(name = "CustomerUserWriteRequest")
    public static final class CustomerUserWrite {
        private Boolean canViewContact;
        private Boolean canViewAddress;
        private Boolean canViewNotes;
        private Boolean canViewMembership;
        private Boolean canViewActivityParticipationCount;
        private Boolean canViewNoWinCount;
        private Instant revokeAt;
        private boolean revokeAtPresent;

        public CustomerUserWrite() {
        }

        /** 只设置原四项开关、不出现 revokeAt 键的兼容构造（缺键=保持）。 */
        public CustomerUserWrite(Boolean canViewContact, Boolean canViewAddress,
                                 Boolean canViewNotes, Boolean canViewMembership) {
            this(canViewContact, canViewAddress, canViewNotes, canViewMembership,
                    false, false);
        }

        /** 设置六项开关、不出现 revokeAt 键的便利构造（缺键=保持）。 */
        public CustomerUserWrite(Boolean canViewContact, Boolean canViewAddress,
                                 Boolean canViewNotes, Boolean canViewMembership,
                                 Boolean canViewActivityParticipationCount,
                                 Boolean canViewNoWinCount) {
            this.canViewContact = canViewContact;
            this.canViewAddress = canViewAddress;
            this.canViewNotes = canViewNotes;
            this.canViewMembership = canViewMembership;
            this.canViewActivityParticipationCount = canViewActivityParticipationCount;
            this.canViewNoWinCount = canViewNoWinCount;
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewContact() {
            return Boolean.TRUE.equals(canViewContact);
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewAddress() {
            return Boolean.TRUE.equals(canViewAddress);
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewNotes() {
            return Boolean.TRUE.equals(canViewNotes);
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewMembership() {
            return Boolean.TRUE.equals(canViewMembership);
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewActivityParticipationCount() {
            return Boolean.TRUE.equals(canViewActivityParticipationCount);
        }

        @Schema(defaultValue = "false")
        public boolean isCanViewNoWinCount() {
            return Boolean.TRUE.equals(canViewNoWinCount);
        }

        @Schema(description = "收回时间；缺省保持原值，显式 null 清空为长期有效")
        public Instant getRevokeAt() {
            return revokeAt;
        }

        @Schema(hidden = true)
        public boolean hasRevokeAt() {
            return revokeAtPresent;
        }

        @JsonSetter("revokeAt")
        public void setRevokeAt(Instant value) {
            revokeAt = value;
            revokeAtPresent = true;
        }

        @JsonSetter("canViewContact")
        public void setCanViewContact(Boolean value) { canViewContact = value; }

        @JsonSetter("canViewAddress")
        public void setCanViewAddress(Boolean value) { canViewAddress = value; }

        @JsonSetter("canViewNotes")
        public void setCanViewNotes(Boolean value) { canViewNotes = value; }

        @JsonSetter("canViewMembership")
        public void setCanViewMembership(Boolean value) { canViewMembership = value; }

        @JsonSetter("canViewActivityParticipationCount")
        public void setCanViewActivityParticipationCount(Boolean value) {
            canViewActivityParticipationCount = value;
        }

        @JsonSetter("canViewNoWinCount")
        public void setCanViewNoWinCount(Boolean value) { canViewNoWinCount = value; }
    }

    /** 创建新客户授权；userId 必填，六项 bool 缺省/NULL=false，收回时间缺省/NULL=长期有效。 */
    @Schema(name = "CustomerUserCreateRequest")
    public record CustomerUserCreateRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED) Long userId,
            @Schema(defaultValue = "false") Boolean canViewContact,
            @Schema(defaultValue = "false") Boolean canViewAddress,
            @Schema(defaultValue = "false") Boolean canViewNotes,
            @Schema(defaultValue = "false") Boolean canViewMembership,
            @Schema(defaultValue = "false") Boolean canViewActivityParticipationCount,
            @Schema(defaultValue = "false") Boolean canViewNoWinCount,
            @Schema(description = "收回时间；缺省或显式 null 表示长期有效") Instant revokeAt) {

        /** 兼容最初四项授权调用；新增两项按默认 false。 */
        public CustomerUserCreateRequest(Long userId, Boolean canViewContact,
                                         Boolean canViewAddress, Boolean canViewNotes,
                                         Boolean canViewMembership, Instant revokeAt) {
            this(userId, canViewContact, canViewAddress, canViewNotes, canViewMembership,
                    false, false, revokeAt);
        }
    }

    @Schema(name = "CustomerUserGrantView")
    public record CustomerUserView(long id, long userId, String name, boolean canViewContact,
                                   boolean canViewAddress, boolean canViewNotes,
                                   boolean canViewMembership,
                                   boolean canViewActivityParticipationCount,
                                   boolean canViewNoWinCount, long grantedBy,
                                   Instant createdAt, Instant updatedAt, Instant revokeAt) {
    }
}
