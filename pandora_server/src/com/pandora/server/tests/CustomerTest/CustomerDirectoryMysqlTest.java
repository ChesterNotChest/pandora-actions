package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerModule.CustomerDirectoryKeys;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiException;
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

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 真实 MySQL 客户目录：排序键写入、改名一致性、可见分组与全局位置分页。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerDirectoryMysqlTest {

    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("仅按名称分组排序：中英文/多音字/符号/# 末位与 128 码点边界")
    void ordersCustomersByNameOnly() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = "DIR" + System.nanoTime();
        String suffix = "-" + token;

        long zhangsan = createId(founder, "张三" + suffix, null, null);
        long alice = createId(founder, "alice" + suffix, "联系人", "13900000001");
        long aming = createId(founder, "阿明" + suffix, null, null);
        long shop = createId(founder, "3号店" + suffix, null, null);
        long symbol = createId(founder, "!符号" + suffix, null, null);
        long chongqing = createId(founder, "重庆" + suffix, null, null);
        long zebra = createId(founder, "zebra" + suffix, null, null);
        long same1 = createId(founder, "同名" + suffix, null, null);
        long same2 = createId(founder, "同名" + suffix, null, null);
        long zhangsanVariant = createId(founder, "张叁" + suffix, null, null);

        CustomerDtos.DirectoryView view = customers.directory(founder, token, 0, 50);
        assertEquals(10, view.result().total());
        List<String> sections = view.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList();
        assertEquals(List.of("A:2:0", "T:2:2", "Z:4:4", "#:2:8"), sections);
        assertEquals(List.of(alice, aming, same1, same2, zebra, zhangsan, zhangsanVariant,
                        chongqing, symbol, shop),
                view.result().items().stream().map(CustomerDtos.Detail::getId).toList());
        // 同名以 ID 稳定区分，跨页顺序一致。
        assertEquals(List.of(same1, same2), view.result().items().stream()
                .filter(item -> item.getName().startsWith("同名"))
                .map(CustomerDtos.Detail::getId).toList());
        CustomerDtos.DirectoryView repeated = customers.directory(founder, token, 0, 50);
        assertEquals(view.result().items().stream().map(CustomerDtos.Detail::getId).toList(),
                repeated.result().items().stream().map(CustomerDtos.Detail::getId).toList());

        // 重固定首选音为 ZHONG（Z 组），与联系人/会员状态无关。
        assertEquals(CustomerDirectoryKeys.of("重庆").group(), 'Z' - 'A');
        assertEquals("ZHONGQING", new String(
                CustomerDirectoryKeys.of("重庆").key(), StandardCharsets.UTF_8));
        Map<String, Object> group = jdbc.queryForMap(
                "select directory_group, hex(directory_key) as k from customer where id=?",
                chongqing);
        assertEquals('Z' - 'A', ((Number) group.get("directory_group")).intValue());

        String zhuang = "庄".repeat(128);
        long fullZhuang = createId(founder, zhuang, null, null);
        Map<String, Object> boundary = jdbc.queryForMap(
                "select directory_group, octet_length(directory_key) as kl, "
                        + "octet_length(directory_name_bytes) as nbl from customer where id=?",
                fullZhuang);
        assertEquals('Z' - 'A', ((Number) boundary.get("directory_group")).intValue());
        assertEquals(768, ((Number) boundary.get("kl")).intValue());
        assertEquals(384, ((Number) boundary.get("nbl")).intValue());

        String longPrefix = "庄".repeat(127);
        long longA = createId(founder, longPrefix + "A", null, null);
        long longB = createId(founder, longPrefix + "B", null, null);
        List<Long> longOrder = customers.directory(founder, longPrefix, 0, 20)
                .result().items().stream().map(CustomerDtos.Detail::getId).toList();
        assertTrue(longOrder.indexOf(longA) < longOrder.indexOf(longB));

        String rawPrefix = "\uD801\uDC00".repeat(127);
        long raw1 = createId(founder, rawPrefix + "\uD801\uDC01", null, null);
        long raw2 = createId(founder, rawPrefix + "\uD801\uDC02", null, null);
        Map<String, Object> rawRow = jdbc.queryForMap(
                "select directory_group, octet_length(directory_key) as kl, "
                        + "octet_length(directory_name_bytes) as nbl from customer where id=?",
                raw1);
        assertEquals(CustomerDirectoryKeys.HASH_GROUP,
                ((Number) rawRow.get("directory_group")).intValue());
        assertEquals(512, ((Number) rawRow.get("kl")).intValue());
        assertEquals(512, ((Number) rawRow.get("nbl")).intValue());
        List<Long> rawOrder = customers.directory(founder, rawPrefix, 0, 20)
                .result().items().stream().map(CustomerDtos.Detail::getId).toList();
        assertTrue(rawOrder.indexOf(raw1) < rawOrder.indexOf(raw2));
    }

    @Test
    @DisplayName("普通新建写入与纯函数一致的排序键并可按目录定位")
    void indexesManuallyCreatedCustomer() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String name = "阿明新建-" + System.nanoTime();
        long id = createId(founder, name, "联系人", "13900000002");

        CustomerDirectoryKeys.Key expected = CustomerDirectoryKeys.of(name);
        Map<String, Object> row = jdbc.queryForMap(
                "select directory_group, directory_key, directory_name_bytes from customer where id=?",
                id);
        assertEquals(expected.group(), ((Number) row.get("directory_group")).intValue());
        assertTrue(Arrays.equals(expected.key(), (byte[]) row.get("directory_key")));
        assertTrue(Arrays.equals(expected.nameBytes(), (byte[]) row.get("directory_name_bytes")));

        CustomerDtos.DirectoryView view = customers.directory(founder, name, 0, 20);
        assertEquals(1, view.result().total());
        assertEquals(List.of("A:1:0"), view.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList());
        assertEquals(id, view.result().items().get(0).getId());
    }

    @Test
    @DisplayName("改名同步换组且失败事务保持原名称、键和分组")
    void keepsDirectoryKeysCurrent() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = "REN" + System.nanoTime();
        long id = createId(founder, "阿明" + token, null, null);

        CustomerDtos.UpdateRequest rename = new CustomerDtos.UpdateRequest();
        rename.setName("张三" + token);
        customers.patch(founder, id, rename);

        CustomerDirectoryKeys.Key renamed = CustomerDirectoryKeys.of("张三" + token);
        Map<String, Object> row = jdbc.queryForMap(
                "select name, directory_group, directory_key from customer where id=?", id);
        assertEquals(renamed.group(), ((Number) row.get("directory_group")).intValue());
        assertTrue(Arrays.equals(renamed.key(), (byte[]) row.get("directory_key")));
        CustomerDtos.DirectoryView view = customers.directory(founder, token, 0, 20);
        assertEquals(List.of("Z:1:0"), view.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList());
        assertEquals(id, view.result().items().get(0).getId());

        CustomerDtos.UpdateRequest invalid = new CustomerDtos.UpdateRequest();
        invalid.setName("   ");
        assertThrows(BusinessException.class, () -> customers.patch(founder, id, invalid));
        Map<String, Object> kept = jdbc.queryForMap(
                "select name, directory_group, directory_key from customer where id=?", id);
        assertEquals("张三" + token, kept.get("name"));
        assertEquals(renamed.group(), ((Number) kept.get("directory_group")).intValue());
        assertTrue(Arrays.equals(renamed.key(), (byte[]) kept.get("directory_key")));
    }

    @Test
    @DisplayName("撤销授权后分组计数与总数排除隐藏客户且字段按授权投影")
    void excludesRevokedCustomersFromSections() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        String token = "VIS" + System.nanoTime();
        long visible = createId(founder, "阿明可见" + token, null, null);
        long revoked = createId(founder, "张三可见" + token, null, null);
        long hidden = createId(founder, "阿明隐藏" + token, null, null);
        customerUsers.create(founder, visible, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, false, false, null));
        customerUsers.create(founder, revoked, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, false, false, null));
        customerUsers.remove(founder, revoked, employee.id());

        CustomerDtos.DirectoryView employeeView = customers.directory(employee, token, 0, 20);
        assertEquals(1, employeeView.result().total());
        assertEquals(List.of("A:1:0"), employeeView.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList());
        CustomerDtos.Detail item = employeeView.result().items().get(0);
        assertEquals(visible, item.getId());
        assertNull(item.getContact());
        assertNull(item.getAddress());
        assertNull(item.getNotes());
        assertNull(item.getMembershipExpiresOn());
        assertNull(item.getActivityParticipationCount());

        CustomerDtos.DirectoryView founderView = customers.directory(founder, token, 0, 20);
        assertEquals(3, founderView.result().total());
        assertEquals(List.of("A:2:0", "Z:1:2"), founderView.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList());
        assertTrue(founderView.result().items().stream()
                .map(CustomerDtos.Detail::getId).toList().containsAll(
                        List.of(visible, revoked, hidden)));
        assertNotNull(founderView.result().items().stream()
                .filter(detail -> detail.getId() == hidden).findFirst().orElseThrow());
    }

    @Test
    @DisplayName("各页分组位置一致且首条位置等于前缀和，分页边界明确")
    void matchesPageRowsToSectionOffsets() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = "PAGE" + System.nanoTime();
        List<Long> created = new ArrayList<>();
        created.add(createId(founder, "阿明" + token, null, null));
        created.add(createId(founder, "白露" + token, null, null));
        created.add(createId(founder, "白雪" + token, null, null));
        created.add(createId(founder, "张三" + token, null, null));
        created.add(createId(founder, "3号" + token, null, null));

        CustomerDtos.DirectoryView full = customers.directory(founder, token, 0, 100);
        assertEquals(5, full.result().total());
        assertEquals(List.of("A:1:0", "B:2:1", "Z:1:3", "#:1:4"), full.sections().stream()
                .map(s -> s.key() + ":" + s.count() + ":" + s.firstOffset()).toList());
        long prefix = 0;
        for (CustomerDtos.DirectorySection section : full.sections()) {
            assertEquals(prefix, section.firstOffset());
            prefix += section.count();
        }
        assertEquals(full.result().total(), prefix);

        List<Long> concatenated = new ArrayList<>();
        for (int page = 0; page < 3; page++) {
            CustomerDtos.DirectoryView view = customers.directory(founder, token, page, 2);
            assertEquals(full.result().total(), view.result().total());
            assertEquals(full.sections(), view.sections());
            assertEquals(full.sections().stream().mapToLong(CustomerDtos.DirectorySection::count).sum(),
                    view.result().total());
            view.result().items().forEach(item -> concatenated.add(item.getId()));
        }
        assertEquals(full.result().items().stream()
                .map(CustomerDtos.Detail::getId).toList(), concatenated);
        CustomerDtos.DirectoryView beyond = customers.directory(founder, token, 5, 2);
        assertEquals(0, beyond.result().items().size());
        assertEquals(full.sections(), beyond.sections());
        assertEquals(5, beyond.result().total());

        CustomerDtos.DirectoryView empty = customers.directory(founder, token + "-NONE", 0, 20);
        assertEquals(0, empty.result().total());
        assertTrue(empty.result().items().isEmpty());
        assertTrue(empty.sections().isEmpty());

        assertThrows(ApiException.class, () -> customers.directory(founder, token, -1, 20));
        assertThrows(ApiException.class, () -> customers.directory(founder, token, 0, 0));
        assertThrows(ApiException.class, () -> customers.directory(founder, token, 0, 101));
        // 原列表契约仍为普通 PageResult，不带分组信息。
        assertNull(customers.page(founder, token, 0, 2).items().get(0).get("sections"));
    }

    @Test
    @DisplayName("目录按客户类型筛选时 sections、分页 total 与权限关键词同源")
    void filtersSectionsAndPagesByCustomerType() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        String token = "TYPE" + System.nanoTime();
        long personalA = createId(founder, "阿明P" + token, "PERSONAL", null, null);
        long enterpriseA = createId(founder, "阿明E" + token, "ENTERPRISE", null, null);
        long personalB = createId(founder, "白雪P" + token, "PERSONAL", null, null);
        long enterpriseB = createId(founder, "白雪E" + token, "ENTERPRISE", null, null);
        customerUsers.create(founder, personalA, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), true, false, false, false, false, false, null));
        customerUsers.create(founder, enterpriseA, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), false, true, false, false, false, false, null));

        CustomerDtos.DirectoryView all = customers.directory(founder, token, 0, 20);
        assertEquals(4, all.result().total());
        assertEquals(List.of("A:2:0", "B:2:2"), sectionSummary(all));
        assertEquals(all.result().total(), sectionSum(all));

        CustomerDtos.DirectoryView personal =
                customers.directory(founder, token, "PERSONAL", 0, 20);
        assertEquals(2, personal.result().total());
        assertEquals(List.of("A:1:0", "B:1:1"), sectionSummary(personal));
        assertEquals(personal.result().total(), sectionSum(personal));
        assertEquals(List.of(personalA, personalB), ids(personal));
        assertEquals(CustomerType.PERSONAL,
                personal.result().items().get(0).getCustomerType());

        CustomerDtos.DirectoryView enterprise =
                customers.directory(founder, token, "ENTERPRISE", 0, 20);
        assertEquals(2, enterprise.result().total());
        assertEquals(List.of(enterpriseA, enterpriseB), ids(enterprise));
        assertEquals(enterprise.result().total(), sectionSum(enterprise));

        CustomerDtos.DirectoryView keywordAndType =
                customers.directory(founder, "P" + token, "PERSONAL", 0, 20);
        assertEquals(2, keywordAndType.result().total());
        assertEquals(List.of(personalA, personalB), ids(keywordAndType));
        CustomerDtos.DirectoryView none =
                customers.directory(founder, "P" + token, "ENTERPRISE", 0, 20);
        assertEquals(0, none.result().total());
        assertTrue(none.sections().isEmpty());

        CustomerDtos.DirectoryView adminPersonal =
                customers.directory(admin, token, "PERSONAL", 0, 20);
        assertEquals(1, adminPersonal.result().total());
        assertEquals(List.of(personalA), ids(adminPersonal));
        CustomerDtos.Detail adminItem = adminPersonal.result().items().get(0);
        assertNotNull(adminItem.getContact());
        assertNull(adminItem.getAddress());
        assertNull(adminItem.getNotes());
        assertNull(adminItem.getMembershipExpiresOn());
        assertNull(adminItem.getActivityParticipationCount());
        assertNull(adminItem.getNoWinCount());
        CustomerDtos.DirectoryView adminEnterprise =
                customers.directory(admin, token, "ENTERPRISE", 0, 20);
        assertEquals(1, adminEnterprise.result().total());
        assertEquals(List.of(enterpriseA), ids(adminEnterprise));

        for (String invalid : new String[]{"ORDINARY", "BAD", "personal"}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> customers.directory(founder, token, invalid, 0, 20));
            assertEquals("VALIDATION_FAILED", failure.code());
            assertTrue(failure.fields().containsKey("customerType"));
        }
    }

    private long createId(PermissionEvaluator.UserFact founder, String name,
                          String contactName, String contactPhone) {
        return createId(founder, name, "ENTERPRISE", contactName, contactPhone);
    }

    private long createId(PermissionEvaluator.UserFact founder, String name, String type,
                          String contactName, String contactPhone) {
        Map<String, Object> created = customers.create(founder, new CustomerDtos.CreateRequest(
                name, type, contactName, contactPhone, null, null,
                LocalDate.of(2028, 1, 1), "12.34", 2, 1));
        return ((Number) created.get("id")).longValue();
    }

    private static List<String> sectionSummary(CustomerDtos.DirectoryView view) {
        return view.sections().stream()
                .map(section -> section.key() + ":" + section.count() + ":" + section.firstOffset())
                .toList();
    }

    private static long sectionSum(CustomerDtos.DirectoryView view) {
        return view.sections().stream().mapToLong(CustomerDtos.DirectorySection::count).sum();
    }

    private static List<Long> ids(CustomerDtos.DirectoryView view) {
        return view.result().items().stream().map(CustomerDtos.Detail::getId).toList();
    }
}
