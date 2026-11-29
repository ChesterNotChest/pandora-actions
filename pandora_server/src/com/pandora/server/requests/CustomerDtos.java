package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonSetter;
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
import java.util.List;
import java.util.Map;

/**
 * 客户、客户会员关系与客户授权的请求/响应形状。
 *
 * <p>客户详情刻意用 Map 组装：五个可见组是“键存在/不存在”的权限事实，
 * 不能用 null 占位代替隐藏。组内字段若有权但未填写，仍保留 null。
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
                    description = "ENTERPRISE 或 ORDINARY")
            String customerType,
            @Schema(maxLength = 64) String contactName,
            @Schema(maxLength = 32) String contactPhone,
            @Schema(maxLength = 512) String address,
            @Schema(maxLength = 2000) String notes) {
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
        private boolean namePresent;
        private boolean customerTypePresent;
        private boolean contactNamePresent;
        private boolean contactPhonePresent;
        private boolean addressPresent;
        private boolean notesPresent;

        @Schema(maxLength = 128, description = "缺省保持；显式 null 拒绝")
        public String getName() { return name; }

        @Schema(implementation = CustomerType.class,
                description = "缺省保持；显式 null 拒绝")
        public String getCustomerType() { return customerType; }

        @Schema(maxLength = 64, description = "缺省保持；空白文本清空为 null")
        public String getContactName() { return contactName; }

        @Schema(maxLength = 32, description = "缺省保持；空白文本清空为 null")
        public String getContactPhone() { return contactPhone; }

        @Schema(maxLength = 512, description = "缺省保持；空白文本清空为 null")
        public String getAddress() { return address; }

        @Schema(maxLength = 2000, description = "缺省保持；空白文本清空为 null")
        public String getNotes() { return notes; }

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
    }

    @Schema(name = "CustomerSummary")
    public record Summary(long id, String name, CustomerType customerType) {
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

        @Schema(nullable = true, description = "无关系或未授权时整个键不存在")
        public BenefitsGroup getMembershipBenefits() {
            return (BenefitsGroup) values.get("membershipBenefits");
        }

        @Schema(nullable = true, description = "无关系或未授权时整个键不存在")
        public ContractsGroup getMembershipContracts() {
            return (ContractsGroup) values.get("membershipContracts");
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
                          @Schema(maxLength = 32) String contactPhone) {
    }

    @Schema(name = "CustomerMembershipBenefitsGroup")
    public record BenefitsGroup(List<BenefitsItem> items, int page, int size, long total) {
    }

    @Schema(name = "CustomerMembershipBenefitsItem")
    public record BenefitsItem(long relationId, String name, String benefitsContent,
                               LocalDate startsOn, LocalDate endsOn) {
    }

    @Schema(name = "CustomerMembershipContractsGroup")
    public record ContractsGroup(List<ContractItem> items, int page, int size, long total) {
    }

    @Schema(name = "CustomerMembershipContractItem")
    public record ContractItem(long relationId, String contractNo, LocalDate signedOn) {
    }

    /**
     * 客户会员三种读取投影的统一分页响应。
     *
     * <p>JSON 形状仍是 {@link PageResult} 的 items/page/size/total/last。Dart 生成器
     * 对无 discriminator 的 oneOf 只产出空类型，会丢掉 items 与分页；因此这里用一个
     * 有类型的投影条目联合模型（{@link MembershipProjectionItem}）承载三种投影的字段，
     * 条目用 NON_NULL 只写当前 projection 实际出现的键，JSON 与既确认形状一致。
     */
    @Schema(name = "CustomerMembershipProjection")
    public record MembershipProjection(List<MembershipProjectionItem> items, int page, int size,
                                       long total, boolean last) {

        public static MembershipProjection management(PageResult<ManagementItem> page) {
            return new MembershipProjection(page.items().stream()
                    .map(item -> new MembershipProjectionItem(item.relationId(), null,
                            item.membershipId(), item.membershipName(), item.benefitsContent(),
                            item.contractNo(), item.signedOn(), item.startsOn(), item.endsOn()))
                    .toList(), page.page(), page.size(), page.total(), page.last());
        }

        public static MembershipProjection benefits(PageResult<BenefitsItem> page) {
            return new MembershipProjection(page.items().stream()
                    .map(item -> new MembershipProjectionItem(item.relationId(), item.name(),
                            null, null, item.benefitsContent(), null, null, item.startsOn(),
                            item.endsOn()))
                    .toList(), page.page(), page.size(), page.total(), page.last());
        }

        public static MembershipProjection contracts(PageResult<ContractItem> page) {
            return new MembershipProjection(page.items().stream()
                    .map(item -> new MembershipProjectionItem(item.relationId(), null, null,
                            null, null, item.contractNo(), item.signedOn(), null, null))
                    .toList(), page.page(), page.size(), page.total(), page.last());
        }
    }

    /**
     * 三种会员投影的条目字段并集；当前 projection 只填充其授权字段，其余为 null
     * 并由 NON_NULL 省略。这样生成客户端得到具体 items 类型，而不是空 oneOf。
     */
    @Schema(name = "CustomerMembershipProjectionItem")
    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record MembershipProjectionItem(long relationId, String name, Long membershipId,
                                           String membershipName, String benefitsContent,
                                           String contractNo, LocalDate signedOn,
                                           LocalDate startsOn, LocalDate endsOn) {
    }

    /** 创始人 management 投影；保留维护所需的定义与合同事实。 */
    @Schema(name = "CustomerMembershipManagementItem")
    public record ManagementItem(long relationId, long membershipId, String membershipName,
                                 String benefitsContent, String contractNo, LocalDate signedOn,
                                 LocalDate startsOn, LocalDate endsOn) {
    }

    /** 客户会员写入；三个日期用字符串接收以给出稳定的字段错误。 */
    @Schema(name = "CustomerMembershipWriteRequest")
    public record CustomerMembershipWrite(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, minimum = "1")
            Long membershipId,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 64)
            String contractNo,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, format = "date",
                    pattern = "^\\d{4}-\\d{2}-\\d{2}$", example = "2025-01-01")
            String signedOn,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, format = "date",
                    pattern = "^\\d{4}-\\d{2}-\\d{2}$", example = "2025-01-01")
            String startsOn,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, format = "date",
                    pattern = "^\\d{4}-\\d{2}-\\d{2}$", example = "2025-12-31")
            String endsOn) {
    }

    @Schema(name = "CustomerUserWriteRequest")
    public record CustomerUserWrite(
            @Schema(defaultValue = "false") Boolean canViewContact,
            @Schema(defaultValue = "false") Boolean canViewAddress,
            @Schema(defaultValue = "false") Boolean canViewNotes,
            @Schema(defaultValue = "false") Boolean canViewMembership,
            @Schema(defaultValue = "false") Boolean canViewContract) {
    }

    @Schema(name = "CustomerUserGrantView")
    public record CustomerUserView(long id, long userId, boolean canViewContact,
                                   boolean canViewAddress, boolean canViewNotes,
                                   boolean canViewMembership, boolean canViewContract,
                                   long grantedBy, boolean active, Instant createdAt,
                                   Instant updatedAt) {
    }
}
