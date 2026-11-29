package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonSetter;
import com.pandora.server.schema.CustomerType;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

/**
 * 客户、客户会员关系与客户授权的请求/响应形状。
 *
 * <p>客户详情刻意用 Map 组装：五个可见组是“键存在/不存在”的权限事实，
 * 不能用 null 占位代替隐藏。组内字段若有权但未填写，仍保留 null。
 */
public final class CustomerDtos {

    private CustomerDtos() {
    }

    /** 创建客户；customerType 用字符串接收后在服务层做严格枚举校验。 */
    public record CreateRequest(
            String name,
            String customerType,
            String contactName,
            String contactPhone,
            String address,
            String notes) {
    }

    /**
     * PATCH 的允许字段。setter 是出现事实的来源：未出现的字段不改，
     * 显式 null 与空白文本按 D1 清空可选值，name/type 的 null 在服务层拒绝。
     */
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

        public String getName() { return name; }
        public String getCustomerType() { return customerType; }
        public String getContactName() { return contactName; }
        public String getContactPhone() { return contactPhone; }
        public String getAddress() { return address; }
        public String getNotes() { return notes; }
        public boolean hasName() { return namePresent; }
        public boolean hasCustomerType() { return customerTypePresent; }
        public boolean hasContactName() { return contactNamePresent; }
        public boolean hasContactPhone() { return contactPhonePresent; }
        public boolean hasAddress() { return addressPresent; }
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

    public record Summary(long id, String name, CustomerType customerType) {
    }

    public record Contact(String contactName, String contactPhone) {
    }

    public record BenefitsGroup(List<BenefitsItem> items, int page, int size, long total) {
    }

    public record BenefitsItem(long relationId, String name, String benefitsContent,
                               LocalDate startsOn, LocalDate endsOn) {
    }

    public record ContractsGroup(List<ContractItem> items, int page, int size, long total) {
    }

    public record ContractItem(long relationId, String contractNo, LocalDate signedOn) {
    }

    /** 创始人 management 投影；保留维护所需的定义与合同事实。 */
    public record ManagementItem(long relationId, long membershipId, String membershipName,
                                 String benefitsContent, String contractNo, LocalDate signedOn,
                                 LocalDate startsOn, LocalDate endsOn) {
    }

    /** 客户会员写入；三个日期用字符串接收以给出稳定的字段错误。 */
    public record CustomerMembershipWrite(Long membershipId, String contractNo,
                                          String signedOn, String startsOn, String endsOn) {
    }

    public record CustomerUserWrite(Boolean canViewContact, Boolean canViewAddress,
                                    Boolean canViewNotes, Boolean canViewMembership,
                                    Boolean canViewContract) {
    }

    public record CustomerUserView(long id, long userId, boolean canViewContact,
                                   boolean canViewAddress, boolean canViewNotes,
                                   boolean canViewMembership, boolean canViewContract,
                                   long grantedBy, boolean active, Instant createdAt,
                                   Instant updatedAt) {
    }
}