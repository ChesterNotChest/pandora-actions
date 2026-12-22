package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionRule;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * cust 权限矩阵增量与既有资源后缀回归。
 *
 * <p>真实读取 V65 之后的 {@code role_permission}：既有 75 格保持不变，
 * cust 6 格，ectr 五职位 view/edit 10 格；共 91 格。
 * slf 的客户范围只认显式 customer_user，不沿组织层级继承。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerPermissionMysqlTest {

    @Autowired
    PermissionService permissions;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    CustomerService customers;
    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("后缀取值：既有八类保留，cust/ectr 已登记，memb 退役且 audt 仍只读")
    void resourceSuffixesIncludeNewBusinessResources() {
        assertEquals(Set.of("user", "task", "dept", "team", "jrnl", "airp", "goal", "audt",
                        "cust", "ectr"),
                java.util.Arrays.stream(PermissionResource.values())
                        .map(Enum::name).collect(java.util.stream.Collectors.toSet()));
        assertEquals(PermissionResource.cust, PermissionRule.parse("mng:view:cust").resource());
        assertThrows(IllegalArgumentException.class, () -> PermissionRule.parse("mng:edit:memb"));
        assertEquals(PermissionResource.ectr, PermissionRule.parse("mng:view:ectr").resource());
        assertEquals(PermissionCriterion.mng, PermissionRule.parse("mng:view:ectr").criterion());
        assertEquals(PermissionResource.audt, PermissionRule.parse("mng:view:audt").resource());
        assertEquals(PermissionOperation.view, PermissionRule.parse("mng:view:audt").operation());
        assertEquals(PermissionCriterion.mng, PermissionRule.parse("mng:view:audt").criterion());
    }

    @Test
    @DisplayName("既有后缀含义不变：task / jrnl 等原语义不因新增 cust 改变")
    void existingSuffixMeaningsRemainUnchanged() {
        assertRule("hie:edit:task", PermissionCriterion.hie, PermissionOperation.edit, PermissionResource.task);
        assertRule("slf:edit:jrnl", PermissionCriterion.slf, PermissionOperation.edit, PermissionResource.jrnl);
        assertRule("mng:view:user", PermissionCriterion.mng, PermissionOperation.view, PermissionResource.user);
        assertRule("crt:edit:dept", PermissionCriterion.crt, PermissionOperation.edit, PermissionResource.dept);
        assertRule("stp:view:airp", PermissionCriterion.stp, PermissionOperation.view, PermissionResource.airp);
        assertRule("mng:edit:team", PermissionCriterion.mng, PermissionOperation.edit, PermissionResource.team);
        assertRule("mng:view:goal", PermissionCriterion.mng, PermissionOperation.view, PermissionResource.goal);
        assertEquals(400, statusOf(() -> permissions.configure(
                Role.ADMIN, "mng:view:jrpc")));
    }

    @Test
    @DisplayName("审计后缀可解析：mng:view:audt 仍只用于只读审计查看")
    void auditSuffixRemainsReadOnly() {
        PermissionRule rule = PermissionRule.parse("mng:view:audt");
        assertEquals(PermissionResource.audt, rule.resource());
        assertEquals(PermissionOperation.view, rule.operation());
        assertEquals(PermissionCriterion.mng,
                permissions.criterion(Role.ADMIN, PermissionOperation.view, PermissionResource.audt));
        assertEquals(PermissionCriterion.stp,
                permissions.criterion(Role.ADMIN, PermissionOperation.edit, PermissionResource.audt));
        // audt 只有 view 行，不存在 edit 业务行。
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from role_permission where resource_name='audt' "
                        + "and operation_name='edit' and disabled=false", Integer.class));
    }

    @Test
    @DisplayName("五职位矩阵与组织层级隔离：cust/ectr 精确增量且上级/管理员不继承客户关联")
    void fivePositionMatrixAndOrganizationIsolation() {
        // 既有 75 格未被覆盖，V65 保留 cust 6 格、新增 ectr 10 格。
        assertEquals(85, jdbc.queryForObject(
                "select count(*) from role_permission where disabled=false "
                        + "and resource_name<>'cust'", Integer.class));
        assertEquals(6, jdbc.queryForObject(
                "select count(*) from role_permission where disabled=false "
                        + "and resource_name='cust'", Integer.class));
        assertEquals(10, jdbc.queryForObject(
                "select count(*) from role_permission where disabled=false "
                        + "and resource_name='ectr'", Integer.class));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from role_permission where resource_name='memb'", Integer.class));

        assertCell(Role.ADMIN, PermissionResource.ectr, "mng", "mng");
        assertCell(Role.FOUNDER, PermissionResource.ectr, "stp", "stp");
        assertCell(Role.DEPARTMENT_HEAD, PermissionResource.ectr, "stp", "stp");
        assertCell(Role.TEAM_LEAD, PermissionResource.ectr, "stp", "stp");
        assertCell(Role.EMPLOYEE, PermissionResource.ectr, "stp", "stp");

        assertCell(Role.FOUNDER, PermissionResource.cust, "mng", "mng");
        assertCell(Role.ADMIN, PermissionResource.cust, "slf", "stp");
        assertCell(Role.DEPARTMENT_HEAD, PermissionResource.cust, "slf", "stp");
        assertCell(Role.TEAM_LEAD, PermissionResource.cust, "slf", "stp");
        assertCell(Role.EMPLOYEE, PermissionResource.cust, "slf", "stp");

        PermissionEvaluator.UserFact employee =
                new PermissionEvaluator.UserFact(830000101L, Role.EMPLOYEE);
        PermissionEvaluator.ResourceFacts ownCustomer =
                new PermissionEvaluator.ResourceFacts(employee, List.of(employee));
        PermissionCriterion custView = permissions.criterion(
                Role.EMPLOYEE, PermissionOperation.view, PermissionResource.cust);
        assertTrue(PermissionEvaluator.allows(employee, custView, ownCustomer));

        // 同级/上级、管理员、审核身份即使能看到同一个人，也不因此获得该客户。
        PermissionEvaluator.UserFact departmentHead =
                new PermissionEvaluator.UserFact(830000102L, Role.DEPARTMENT_HEAD);
        PermissionEvaluator.UserFact teamLead =
                new PermissionEvaluator.UserFact(830000103L, Role.TEAM_LEAD);
        PermissionEvaluator.UserFact admin =
                new PermissionEvaluator.UserFact(830000104L, Role.ADMIN);
        PermissionEvaluator.UserFact reviewer =
                new PermissionEvaluator.UserFact(830000105L, Role.DEPARTMENT_HEAD);
        for (PermissionEvaluator.UserFact outsider : List.of(departmentHead, teamLead, admin, reviewer)) {
            assertFalse(PermissionEvaluator.allows(outsider, custView, ownCustomer),
                    outsider.role() + " 不得继承员工的客户关联");
        }

        // 创始人 mng 在无关联时仍可全量查看；普通人的 slf 不能靠组织层级扩展。
        PermissionEvaluator.UserFact founder =
                new PermissionEvaluator.UserFact(830000106L, Role.FOUNDER);
        assertTrue(PermissionEvaluator.allows(founder,
                permissions.criterion(Role.FOUNDER, PermissionOperation.view, PermissionResource.cust),
                new PermissionEvaluator.ResourceFacts(founder, List.of())));
    }

    @Test
    @DisplayName("客户类型往返")
    void customerTypeRoundTrip() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        Map<String, Object> enterprise = customers.create(founder, new CustomerDtos.CreateRequest(
                "  Acme  ", "ENTERPRISE", " Alice ", " 13800000000 ", " Road 1 ", " Notes "));
        long id = ((Number) enterprise.get("id")).longValue();
        assertEquals("Acme", enterprise.get("name"));
        assertEquals(CustomerType.ENTERPRISE, enterprise.get("customerType"));
        CustomerDtos.Contact contact = (CustomerDtos.Contact) enterprise.get("contact");
        assertEquals("Alice", contact.contactName());
        assertEquals("13800000000", contact.contactPhone());
        assertEquals("Road 1", enterprise.get("address"));
        assertEquals("Notes", enterprise.get("notes"));

        Map<String, Object> read = customers.get(founder, id);
        assertEquals(enterprise, read);
        assertFalse(read.containsKey("membershipId"));
        assertFalse(read.containsKey("currentMembershipId"));
        assertFalse(read.containsKey("isMember"));
        assertFalse(read.containsKey("qualificationStatus"));
        assertNull(read.get("membershipExpiresOn"));
        assertNull(read.get("benefitsReturnedAmount"));
        assertEquals(0, read.get("activityParticipationCount"));
        assertEquals(0, read.get("noWinCount"));

        Map<String, Object> ordinary = customers.create(founder, new CustomerDtos.CreateRequest(
                " 普通客户 ", "PERSONAL", "  ", " ", null, "   "));
        assertEquals(CustomerType.PERSONAL, ordinary.get("customerType"));
        assertEquals("普通客户", ordinary.get("name"));
        assertTrue(ordinary.containsKey("contact"));
        assertNull(((CustomerDtos.Contact) ordinary.get("contact")).contactName());
        assertTrue(ordinary.containsKey("address"));
        assertNull(ordinary.get("address"));
        assertTrue(ordinary.containsKey("notes"));
        assertNull(ordinary.get("notes"));
        assertTrue(ordinary.containsKey("membershipExpiresOn"));
        assertNull(ordinary.get("membershipExpiresOn"));
        assertTrue(ordinary.containsKey("benefitsReturnedAmount"));
        assertNull(ordinary.get("benefitsReturnedAmount"));
        assertTrue(ordinary.containsKey("activityParticipationCount"));
        assertTrue(ordinary.containsKey("noWinCount"));
        assertNull(((CustomerDtos.Contact) ordinary.get("contact")).contactPhone());
    }

    @Test
    @DisplayName("旧值 ORDINARY 在普通创建与编辑均整单拒绝且不落库")
    void rejectsOrdinaryCustomerType() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long before = customerCount();

        assertInvalid("customerType", () -> create(founder, "旧值创建客户", "ORDINARY",
                "联系人", "13800000000", "地址", "备注"));
        assertEquals(before, customerCount());

        Map<String, Object> existing = create(founder, "旧值编辑客户", "PERSONAL",
                "原联系人", "13800000000", "原地址", "原备注");
        long id = ((Number) existing.get("id")).longValue();
        CustomerDtos.UpdateRequest patch = new CustomerDtos.UpdateRequest();
        patch.setCustomerType("ORDINARY");
        patch.setContactPhone("13900000000");
        assertInvalid("customerType", () -> customers.patch(founder, id, patch));
        Map<String, Object> kept = customers.get(founder, id);
        assertEquals(CustomerType.PERSONAL, kept.get("customerType"));
        assertEquals("原联系人", ((CustomerDtos.Contact) kept.get("contact")).contactName());
        assertEquals("13800000000", ((CustomerDtos.Contact) kept.get("contact")).contactPhone());
        assertEquals("原地址", kept.get("address"));
        assertEquals("原备注", kept.get("notes"));
        assertEquals(before + 1, customerCount());
    }

    @Test
    @DisplayName("字段边界与整单拒绝")
    void fieldBoundariesRejectWholeRequest() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long before = customerCount();

        String name128 = "客".repeat(128);
        assertEquals(name128, create(founder, name128, "ENTERPRISE", null, null, null, null)
                .get("name"));
        assertInvalid("name", () -> create(founder, "客".repeat(129),
                "ENTERPRISE", null, "111", null, null));
        assertEquals(before + 1, customerCount());

        assertInvalid("customerType", () -> create(founder, "合法名称", "BAD",
                "联系人", "13800000000", null, null));
        assertInvalid("customerType", () -> create(founder, "合法名称", "ORDINARY",
                "联系人", "13800000000", null, null));
        assertInvalid("customerType", () -> create(founder, "合法名称", null,
                "联系人", "13800000000", null, null));

        create(founder, "联系人上限", "ENTERPRISE", "c".repeat(64), "13800000000",
                "a".repeat(512), "n".repeat(2000));
        long afterMax = customerCount();
        assertInvalid("contactName", () -> create(founder, "联系人超限", "ENTERPRISE",
                "c".repeat(65), "13800000000", null, null));
        assertInvalid("contactPhone", () -> create(founder, "电话非法", "ENTERPRISE",
                "c", "111", null, null));
        assertInvalid("contactPhone", () -> create(founder, "电话超长", "ENTERPRISE",
                "c", "138000000001", null, null));
        assertInvalid("address", () -> create(founder, "地址超限", "ENTERPRISE",
                "c", "13800000000", "a".repeat(513), null));
        assertInvalid("notes", () -> create(founder, "备注超限", "ENTERPRISE",
                "c", "13800000000", null, "n".repeat(2001)));
        assertEquals(afterMax, customerCount());

        create(founder, "😀".repeat(128), "ENTERPRISE", null, null, null, null);
        long afterEmoji = customerCount();
        assertInvalid("name", () -> create(founder, "😀".repeat(129),
                "ENTERPRISE", null, null, null, null));
        assertEquals(afterEmoji, customerCount());

        Map<String, Object> base = create(founder, "Patch Base", "ENTERPRISE",
                "Alice", "13800000000", "Road", "Note");
        long id = ((Number) base.get("id")).longValue();
        CustomerDtos.UpdateRequest invalidPatch = new CustomerDtos.UpdateRequest();
        invalidPatch.setName(null);
        invalidPatch.setContactPhone("999");
        assertInvalid("name", () -> customers.patch(founder, id, invalidPatch));
        CustomerDtos.Contact unchanged = (CustomerDtos.Contact) customers.get(founder, id).get("contact");
        assertEquals("13800000000", unchanged.contactPhone());
        assertEquals("Patch Base", customers.get(founder, id).get("name"));

        CustomerDtos.UpdateRequest badType = new CustomerDtos.UpdateRequest();
        badType.setCustomerType("NOPE");
        badType.setContactPhone("222");
        assertInvalid("customerType", () -> customers.patch(founder, id, badType));
        assertEquals("13800000000", ((CustomerDtos.Contact) customers.get(founder, id).get("contact"))
                .contactPhone());
        CustomerDtos.UpdateRequest legacyType = new CustomerDtos.UpdateRequest();
        legacyType.setCustomerType("ORDINARY");
        legacyType.setContactPhone("223");
        assertInvalid("customerType", () -> customers.patch(founder, id, legacyType));
        assertEquals("13800000000", ((CustomerDtos.Contact) customers.get(founder, id).get("contact"))
                .contactPhone());

        CustomerDtos.UpdateRequest clearPhone = new CustomerDtos.UpdateRequest();
        clearPhone.setContactPhone("   ");
        customers.patch(founder, id, clearPhone);
        assertNull(((CustomerDtos.Contact) customers.get(founder, id).get("contact"))
                .contactPhone());
        CustomerDtos.UpdateRequest keepPhone = new CustomerDtos.UpdateRequest();
        keepPhone.setContactName("   ");
        customers.patch(founder, id, keepPhone);
        assertNull(((CustomerDtos.Contact) customers.get(founder, id).get("contact"))
                .contactName());
    }

    @Test
    @DisplayName("创始人全量且普通关联只读")
    void founderSeesAllAndRelatedUserIsReadOnly() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        Map<String, Object> first = create(founder, "关联客户", "ENTERPRISE", null, null, null, null);
        Map<String, Object> second = create(founder, "未关联客户", "PERSONAL", null, null, null, null);
        long firstId = ((Number) first.get("id")).longValue();
        long secondId = ((Number) second.get("id")).longValue();
        customerUsers.create(founder, firstId, new CustomerDtos.CustomerUserCreateRequest(admin.id(), false, false, false, false, null));

        PageResult<Map<String, Object>> adminPage = customers.page(admin, null, 0, 20);
        assertEquals(1, adminPage.total());
        assertEquals(firstId, ((Number) adminPage.items().get(0).get("id")).longValue());

        PageResult<Map<String, Object>> founderPage = customers.page(founder, null, 0, 20);
        assertEquals(customerCount(), founderPage.total());

        Map<String, Object> adminDetail = customers.get(admin, firstId);
        assertEquals(firstId, adminDetail.get("id"));
        assertFalse(adminDetail.containsKey("contact"));
        assertForbidden(() -> customers.get(admin, secondId));

        CustomerDtos.UpdateRequest edit = new CustomerDtos.UpdateRequest();
        edit.setContactName("不能写");
        assertForbidden(() -> customers.patch(admin, firstId, edit));
        assertForbidden(() -> create(admin, "管理员不能建", "ENTERPRISE",
                null, null, null, null));
    }

    @Test
    @DisplayName("逐组字段不泄露")
    void groupsAreProjectedByTheirOwnBooleans() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        Map<String, Object> customer = customers.create(founder, new CustomerDtos.CreateRequest(
                "投影客户", "ENTERPRISE", "Alice", "13800000000", "Road 1", "内部备注",
                java.time.LocalDate.parse("2026-12-31"), "1234567890123456.78", 7, 3));
        long customerId = ((Number) customer.get("id")).longValue();

        PermissionEvaluator.UserFact contactOnly = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                contactOnly.id(), true, false, false, false, null));
        Map<String, Object> contactView = customers.get(contactOnly, customerId);
        assertTrue(contactView.containsKey("contact"));
        assertFalse(contactView.containsKey("address"));
        assertFalse(contactView.containsKey("notes"));
        assertFalse(contactView.containsKey("membershipExpiresOn"));
        assertFalse(contactView.containsKey("benefitsReturnedAmount"));
        assertFalse(contactView.containsKey("activityParticipationCount"));
        assertFalse(contactView.containsKey("noWinCount"));
        assertFalse(contactView.containsKey("membershipBenefits"));

        PermissionEvaluator.UserFact benefitOnly = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                benefitOnly.id(), false, false, false, true, null));
        Map<String, Object> benefitView = customers.get(benefitOnly, customerId);
        assertFalse(benefitView.containsKey("contact"));
        assertFalse(benefitView.containsKey("address"));
        assertFalse(benefitView.containsKey("notes"));
        assertEquals(java.time.LocalDate.parse("2026-12-31"),
                benefitView.get("membershipExpiresOn"));
        assertEquals("1234567890123456.78", benefitView.get("benefitsReturnedAmount"));
        assertFalse(benefitView.containsKey("activityParticipationCount"));
        assertFalse(benefitView.containsKey("noWinCount"));
        assertFalse(benefitView.containsKey("membershipBenefits"));
    }

    @Test
    @DisplayName("撤销后分页与详情一致")
    void 撤销后分页与详情一致() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = ((Number) create(founder, "撤销客户", "ENTERPRISE",
                null, null, null, null).get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(employee.id(), true, false, false, false, null));

        assertEquals(1, customers.page(employee, null, 0, 20).total());
        assertEquals(customerId, customers.get(employee, customerId).get("id"));

        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, customers.page(employee, null, 0, 20).total());
        assertForbidden(() -> customers.get(employee, customerId));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()),
                "人工收回物理删除关系行");

        // 重复收回幂等成功，仍无关系行。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
    }

    @Test
    @DisplayName("无关联真实ID与不存在ID对非mng一致403，founder不存在404")
    void detailDoesNotRevealCustomerExistence() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long realId = ((Number) create(founder, "真实客户", "ENTERPRISE",
                null, null, null, null).get("id")).longValue();
        long missingId = Long.MAX_VALUE - 7;

        assertEquals(403, statusOf(() -> customers.get(employee, realId)));
        assertEquals(403, statusOf(() -> customers.get(employee, missingId)));
        assertEquals(404, statusOf(() -> customers.get(founder, missingId)));
    }

    @Test
    @DisplayName("五职位与四项原授权 16 种组合")
    void everyRoleAndBaseBooleanCombinationKeepsListAndDetailSame() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        Map<String, Object> customer = customers.create(founder, new CustomerDtos.CreateRequest(
                "组合客户", "ENTERPRISE", "Alice", "13800000000", "Road", "Note",
                java.time.LocalDate.parse("2027-01-01"), "10.00", 2, 1));
        long customerId = ((Number) customer.get("id")).longValue();

        for (Role role : List.of(Role.ADMIN, Role.DEPARTMENT_HEAD, Role.TEAM_LEAD,
                Role.EMPLOYEE)) {
            PermissionEvaluator.UserFact actor = users.create(role);
            for (int mask = 0; mask < 16; mask++) {
                boolean contact = (mask & 1) != 0;
                boolean address = (mask & 2) != 0;
                boolean notes = (mask & 4) != 0;
                boolean benefits = (mask & 8) != 0;
                if (mask == 0) {
                    customerUsers.create(founder, customerId,
                            new CustomerDtos.CustomerUserCreateRequest(
                                    actor.id(), contact, address, notes, benefits, null));
                } else {
                    customerUsers.update(founder, customerId, actor.id(),
                            new CustomerDtos.CustomerUserWrite(contact, address, notes, benefits));
                }

                Map<String, Object> detail = customers.get(actor, customerId);
                assertEquals(contact, detail.containsKey("contact"), role + " contact " + mask);
                assertEquals(address, detail.containsKey("address"), role + " address " + mask);
                assertEquals(notes, detail.containsKey("notes"), role + " notes " + mask);
                assertEquals(benefits, detail.containsKey("membershipExpiresOn"),
                        role + " membership date " + mask);
                assertEquals(benefits, detail.containsKey("benefitsReturnedAmount"),
                        role + " amount " + mask);
                assertFalse(detail.containsKey("activityParticipationCount"));
                assertFalse(detail.containsKey("noWinCount"));
                assertFalse(detail.containsKey("membershipBenefits"));
                PageResult<Map<String, Object>> page =
                        customers.page(actor, "组合客户", 0, 20);
                assertEquals(1, page.total(), role + " total " + mask);
                assertEquals(customerId,
                        ((Number) page.items().get(0).get("id")).longValue(),
                        role + " id " + mask);
            }
        }

        Map<String, Object> founderDetail = customers.get(founder, customerId);
        assertTrue(founderDetail.containsKey("contact"));
        assertTrue(founderDetail.containsKey("address"));
        assertTrue(founderDetail.containsKey("notes"));
        assertTrue(founderDetail.containsKey("membershipExpiresOn"));
        assertTrue(founderDetail.containsKey("benefitsReturnedAmount"));
        assertTrue(founderDetail.containsKey("activityParticipationCount"));
        assertTrue(founderDetail.containsKey("noWinCount"));
        assertFalse(founderDetail.containsKey("membershipBenefits"));
        assertEquals(customerCount(), customers.page(founder, null, 0, 20).total());
    }

    private Map<String, Object> create(PermissionEvaluator.UserFact actor, String name,
                                       String type, String contactName, String phone,
                                       String address, String notes) {
        return customers.create(actor, new CustomerDtos.CreateRequest(
                name, type, contactName, phone, address, notes));
    }

    private long customerCount() {
        return jdbc.queryForObject("select count(*) from customer", Long.class);
    }

    private static BusinessException assertInvalid(String field, Runnable work) {
        BusinessException ex = assertThrows(BusinessException.class, work::run);
        assertEquals("VALIDATION_FAILED", ex.code());
        assertEquals(400, ex.status());
        assertTrue(ex.fields().containsKey(field), ex.fields().toString());
        return ex;
    }

    private static void assertForbidden(Runnable work) {
        assertEquals(403, statusOf(work));
    }

    private void assertCell(Role role, PermissionResource resource, String view, String edit) {
        assertEquals(PermissionCriterion.valueOf(view),
                permissions.criterion(role, PermissionOperation.view, resource),
                role + ":view:" + resource);
        assertEquals(PermissionCriterion.valueOf(edit),
                permissions.criterion(role, PermissionOperation.edit, resource),
                role + ":edit:" + resource);
    }

    private static void assertRule(String name, PermissionCriterion criterion,
                                   PermissionOperation operation, PermissionResource resource) {
        PermissionRule rule = PermissionRule.parse(name);
        assertEquals(criterion, rule.criterion(), name);
        assertEquals(operation, rule.operation(), name);
        assertEquals(resource, rule.resource(), name);
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (com.pandora.server.services.shared.BusinessException ex) {
            return ex.status();
        }
    }
}
