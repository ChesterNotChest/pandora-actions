package com.pandora.server.tests.CustomerLiaisonTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerLiaisonService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.lang.reflect.Method;
import java.lang.reflect.RecordComponent;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户对接记录的 MySQL 事实、作者投影、排序、正文边界与追加写入。
 *
 * <p>仓储只暴露追加保存与读取；既有测试数据由 JDBC 直接落入真实 MySQL，读取全程走
 * {@link CustomerLiaisonService} 和真实授权关系，不使用内存替身。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerLiaisonMysqlTest {

    @Autowired CustomerLiaisonService liaisons;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired ObjectMapper json;

    @Test
    @DisplayName("最小字段往返")
    void minimalFieldsRoundTrip() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact author = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "最小字段客户");
        Instant liaisonAt = Instant.parse("2026-06-01T12:34:56.789Z");
        long id = insert(customerId, author.id(), liaisonAt, "第一条\n正文");

        PageResult<CustomerDtos.LiaisonItem> page = liaisons.page(founder, customerId, 0, 20);
        assertEquals(1, page.items().size());
        CustomerDtos.LiaisonItem item = page.items().get(0);
        assertEquals(id, item.id());
        assertEquals(customerId, item.customerId());
        assertEquals(author.id(), item.authorUserId());
        assertEquals(authorName(author.id()), item.authorName());
        assertEquals(liaisonAt, item.liaisonAt());
        assertEquals("第一条\n正文", item.content());
        assertEquals(com.pandora.server.schema.LiaisonStatus.APPROVED, item.status());
        assertEquals(null, item.reviewerUserId());
        assertEquals(null, item.reviewedAt());

        assertEquals(List.of("id", "customerId", "authorUserId", "authorName",
                        "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt",
                        "reviewComment", "positionPage", "positionIndex"),
                Arrays.stream(CustomerDtos.LiaisonItem.class.getRecordComponents())
                        .map(RecordComponent::getName).toList());
        JsonNode serialized = json.readTree(json.writeValueAsString(item));
        Set<String> names = new HashSet<>();
        serialized.propertyNames().forEach(names::add);
        assertEquals(Set.of("id", "customerId", "authorUserId", "authorName",
                "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt"), names);
        assertEquals("2026-06-01T12:34:56.789Z", serialized.path("liaisonAt").asText());
        assertEquals(customerId, serialized.path("customerId").asLong());
        assertEquals(author.id(), serialized.path("authorUserId").asLong());
        assertEquals(authorName(author.id()), serialized.path("authorName").asText());

        List<String> columns = jdbc.queryForList(
                "select column_name from information_schema.columns "
                        + "where table_schema=database() and table_name='liaison' "
                        + "order by ordinal_position", String.class);
        assertEquals(List.of("id", "customer_id", "author_user_id", "liaison_at", "content",
                        "status", "reviewer_user_id", "reviewed_at", "review_comment"),
                columns);
        List<String> indexColumns = jdbc.queryForList(
                "select column_name from information_schema.statistics "
                        + "where table_schema=database() and table_name='liaison' "
                        + "and index_name='idx_liaison_customer_time' order by seq_in_index",
                String.class);
        assertEquals(List.of("customer_id", "liaison_at", "id"), indexColumns);
        assertEquals(List.of("author_user_id"), jdbc.queryForList(
                "select column_name from information_schema.statistics "
                        + "where table_schema=database() and table_name='liaison' "
                        + "and index_name='idx_liaison_author' order by seq_in_index",
                String.class));
        java.util.Map<String, Object> foreignKey = jdbc.queryForMap(
                "select referenced_table_name, delete_rule, update_rule "
                        + "from information_schema.referential_constraints "
                        + "where constraint_schema=database() "
                        + "and constraint_name='fk_liaison_customer'");
        assertEquals("customer", foreignKey.get("referenced_table_name"));
        assertEquals("RESTRICT", foreignKey.get("delete_rule"));
        assertEquals("RESTRICT", foreignKey.get("update_rule"));
        java.util.Map<String, Object> authorForeignKey = jdbc.queryForMap(
                "select referenced_table_name, delete_rule, update_rule "
                        + "from information_schema.referential_constraints "
                        + "where constraint_schema=database() "
                        + "and constraint_name='fk_liaison_author'");
        assertEquals("app_user", authorForeignKey.get("referenced_table_name"));
        assertEquals("RESTRICT", authorForeignKey.get("delete_rule"));
        assertEquals("RESTRICT", authorForeignKey.get("update_rule"));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from information_schema.table_constraints "
                        + "where constraint_schema=database() and table_name='liaison' "
                        + "and constraint_name='ck_liaison_content' and constraint_type='CHECK'",
                Integer.class));
        assertTrue(Arrays.stream(CustomerLiaisonRepository.class.getMethods())
                .anyMatch(method -> method.getName().equals("findPageWithAuthorName")));
        assertTrue(Arrays.stream(CustomerLiaisonRepository.class.getMethods())
                .noneMatch(method -> method.getName().equals(
                        "findByCustomerIdOrderByLiaisonAtDescIdDesc")));
        assertTrue(Arrays.stream(CustomerLiaisonRepository.class.getMethods())
                .anyMatch(method -> method.getName().equals("save")));
        assertTrue(Arrays.stream(CustomerLiaisonRepository.class.getMethods())
                .map(Method::getName)
                .noneMatch(name -> name.startsWith("insert")
                        || name.startsWith("update") || name.startsWith("delete")));

        // 同页多作者、改名投影、离职作者和空名回退。
        PermissionEvaluator.UserFact renamed = users.create(Role.EMPLOYEE);
        // 记录作者不需要管理员职位；单管理员约束下使用另一名普通作者验证投影。
        PermissionEvaluator.UserFact another = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact departed = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact blank = users.create(Role.EMPLOYEE);
        insert(customerId, renamed.id(), liaisonAt.plusSeconds(1), "改名作者记录");
        insert(customerId, another.id(), liaisonAt.plusSeconds(2), "第二作者记录");
        insert(customerId, departed.id(), liaisonAt.plusSeconds(3), "离职作者记录");
        insert(customerId, blank.id(), liaisonAt.plusSeconds(4), "空名作者记录");
        jdbc.update("update app_user set real_name=? where user_id=?",
                "改名后的作者", renamed.id());
        jdbc.update("update app_user set status='DISABLED' where user_id=?", departed.id());
        jdbc.update("update app_user set real_name='' where user_id=?", blank.id());

        PageResult<CustomerDtos.LiaisonItem> authored = liaisons.page(founder, customerId, 0, 20);
        assertEquals(5, authored.items().size());
        assertEquals("改名后的作者", itemFor(authored, renamed.id()).authorName());
        assertEquals(authorName(another.id()), itemFor(authored, another.id()).authorName());
        assertEquals(authorName(departed.id()), itemFor(authored, departed.id()).authorName());
        assertEquals(String.valueOf(blank.id()), itemFor(authored, blank.id()).authorName());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from app_user where user_id=? and status='DISABLED'",
                Integer.class, departed.id()));
        Set<Long> authorIds = new HashSet<>();
        authored.items().forEach(row -> authorIds.add(row.authorUserId()));
        assertEquals(5, authorIds.size());
    }

    @Test
    @DisplayName("同毫秒排序")
    void sameMillisecondOrderAndCrossPageStability() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "同毫秒客户");
        long otherCustomerId = createCustomer(founder, "同毫秒他客户");
        Instant earlier = Instant.parse("2026-07-01T00:00:00.100Z");
        Instant later = Instant.parse("2026-07-01T00:00:00.200Z");

        List<Long> ids = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            ids.add(insert(customerId, founder.id(), earlier, "同毫秒早-" + i));
        }
        for (int i = 0; i < 5; i++) {
            ids.add(insert(customerId, founder.id(), later, "同毫秒晚-" + i));
        }
        for (int i = 0; i < 3; i++) {
            insert(otherCustomerId, founder.id(), later, "他客户-" + i);
        }

        List<Long> expected = new ArrayList<>();
        for (int i = 4; i >= 0; i--) {
            expected.add(ids.get(5 + i));
        }
        for (int i = 4; i >= 0; i--) {
            expected.add(ids.get(i));
        }

        List<Long> actual = new ArrayList<>();
        PageResult<CustomerDtos.LiaisonItem> first = liaisons.page(founder, customerId, 0, 4);
        PageResult<CustomerDtos.LiaisonItem> second = liaisons.page(founder, customerId, 1, 4);
        PageResult<CustomerDtos.LiaisonItem> third = liaisons.page(founder, customerId, 2, 4);
        first.items().forEach(item -> actual.add(item.id()));
        second.items().forEach(item -> actual.add(item.id()));
        third.items().forEach(item -> actual.add(item.id()));

        assertEquals(10, first.total());
        assertEquals(expected, actual);
        assertEquals(4, first.items().size());
        assertEquals(4, second.items().size());
        assertEquals(2, third.items().size());
        assertFalse(first.last());
        assertFalse(second.last());
        assertTrue(third.last());
        assertEquals(expected.size(), new HashSet<>(actual).size());

        PageResult<CustomerDtos.LiaisonItem> other = liaisons.page(founder, otherCustomerId, 0, 20);
        assertEquals(3, other.total());
        assertTrue(other.items().stream().allMatch(item -> item.customerId() == otherCustomerId));
    }

    @Test
    @DisplayName("正文完整返回")
    void fullContentAndDatabaseBoundaries() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "正文边界客户");
        String prefix = "第一行\n<b>不是富文本</b>";
        int prefixCodePoints = prefix.codePointCount(0, prefix.length());
        String content = prefix + "字".repeat(4000 - prefixCodePoints);
        assertEquals(4000, content.codePointCount(0, content.length()));
        Instant liaisonAt = Instant.parse("2026-08-01T08:00:00.000Z");

        long id = insert(customerId, founder.id(), liaisonAt, content);
        CustomerDtos.LiaisonItem item = liaisons.page(founder, customerId, 0, 20).items().get(0);
        assertEquals(id, item.id());
        assertEquals(content, item.content());
        assertTrue(item.content().contains("\n"));
        assertTrue(item.content().contains("<b>不是富文本</b>"));

        // MySQL 8.4 将 CHECK 违约报成 3819，Spring 归入 UncategorizedSQLException；
        // 这里只断言数据库确实拒绝，不把驱动的异常翻译类型当成业务合同。
        DataAccessException empty = assertThrows(DataAccessException.class,
                () -> insert(customerId, founder.id(), liaisonAt, ""));
        assertTrue(empty.getMessage().contains("ck_liaison_content"));
        DataAccessException tooLong = assertThrows(DataAccessException.class,
                () -> insert(customerId, founder.id(), liaisonAt, "x".repeat(4001)));
        assertTrue(tooLong.getMessage().contains("ck_liaison_content"));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from liaison where customer_id=?", Integer.class, customerId));
    }

    @Test
    @DisplayName("只读查询")
    void successfulEmptyFailedAndRetriedReadsDoNotWrite() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact unconnected = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "只读客户");
        long emptyCustomerId = createCustomer(founder, "只读空客户");
        insert(customerId, founder.id(), Instant.parse("2026-09-01T00:00:00.000Z"), "只读正文");

        long liaisonBefore = count("liaison");
        long customerUserBefore = count("customer_user");
        long customerBefore = count("customer");

        liaisons.page(founder, customerId, 0, 20);
        PageResult<CustomerDtos.LiaisonItem> empty = liaisons.page(founder, emptyCustomerId, 0, 20);
        assertTrue(empty.items().isEmpty());
        assertEquals(0, empty.total());

        ApiException invalid = assertThrows(ApiException.class,
                () -> liaisons.page(founder, customerId, 0, 0));
        assertEquals(ErrorCode.VALIDATION_FAILED, invalid.getCode());
        assertTrue(invalid.getFields().containsKey("size"));

        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> liaisons.page(unconnected, customerId, 0, 20));
        assertEquals(403, forbidden.status());
        BusinessException missingForbidden = assertThrows(BusinessException.class,
                () -> liaisons.page(unconnected, Long.MAX_VALUE - 9, 0, 20));
        assertEquals(403, missingForbidden.status());

        assertEquals(1, liaisons.page(founder, customerId, 0, 20).total());
        assertEquals(liaisonBefore, count("liaison"));
        assertEquals(customerUserBefore, count("customer_user"));
        assertEquals(customerBefore, count("customer"));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, unconnected.id()));
    }

    @Test
    @DisplayName("删除个人请求通知后仍可从客户详情审核")
    void detailReviewSurvivesPersonalDelete() {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "删除通知后审核客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        CustomerDtos.LiaisonItem pending = liaisons.create(employee, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(
                        Instant.parse("2026-12-01T00:00:00Z"), "待审正文"));
        long requestId = jdbc.queryForObject("select id from notification "
                        + "where target_type='CUSTOMER_LIAISON' and target_id=? "
                        + "and event_type='CUSTOMER_LIAISON_REQUESTED'",
                Long.class, pending.id());
        jdbc.update("delete from notification_user where notification_id=? and user_id=?",
                requestId, founder.id());

        CustomerDtos.LiaisonItem reviewed = liaisons.review(founder, customerId, pending.id(),
                new CustomerDtos.CustomerLiaisonReviewRequest(
                        com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT,
                        null));
        assertEquals(com.pandora.server.schema.LiaisonStatus.APPROVED, reviewed.status());
        assertEquals(1, jdbc.queryForObject("select count(*) from notification_user "
                        + "where notification_id in (select id from notification "
                        + "where target_type='CUSTOMER_LIAISON' and target_id=? "
                        + "and event_type='CUSTOMER_LIAISON_APPROVED') and user_id=?",
                Integer.class, pending.id(), employee.id()));
    }

    @Test
    void authorRevokedReceivesNoResult() {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "撤权后审核客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                author.id(), false, false, false, false, null));
        var pending = liaisons.create(author, customerId, new CustomerDtos.CustomerLiaisonCreateRequest(
                Instant.parse("2026-12-01T00:00:00Z"), "撤权前提交"));
        long eventId = jdbc.queryForObject("select id from notification where target_type='CUSTOMER_LIAISON'"
                + " and target_id=? and event_type='CUSTOMER_LIAISON_REQUESTED'", Long.class, pending.id());
        customerUsers.remove(founder, customerId, author.id());
        var denied = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> liaisons.get(author, customerId, pending.id()));
        assertEquals("FORBIDDEN", denied.code());

        var approved = liaisons.review(founder, customerId, pending.id(),
                new CustomerDtos.CustomerLiaisonReviewRequest(
                        com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT, null));
        assertEquals(com.pandora.server.schema.LiaisonStatus.APPROVED, approved.status());
        assertEquals("APPROVED", jdbc.queryForObject("select resolution_state from notification where id=?",
                String.class, eventId));
        assertEquals(1, jdbc.queryForObject("select count(*) from notification_user where notification_id=?"
                + " and user_id=?", Integer.class, eventId, founder.id()));
        assertEquals(0, jdbc.queryForObject("select count(*) from notification_user inbox"
                + " join notification event on event.id=inbox.notification_id"
                + " where inbox.user_id=? and event.target_type='CUSTOMER_LIAISON' and event.target_id=?",
                Integer.class, author.id(), pending.id()));
        assertEquals(1, jdbc.queryForObject("select count(*) from business_audit_log where target_id=?"
                + " and actor_user_id=? and action_code='CUSTOMER_LIAISON_REVIEW' and success=true",
                Integer.class, customerId, founder.id()));
    }

    @Test
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.NOT_SUPPORTED)
    void duplicateAndConcurrentReviewAtMostOnce() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "并发审核客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        var pending = liaisons.create(employee, customerId, new CustomerDtos.CustomerLiaisonCreateRequest(
                Instant.parse("2026-12-01T00:00:00Z"), "并发审核正文"));
        var request = new CustomerDtos.CustomerLiaisonReviewRequest(
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT, null);
        var start = new java.util.concurrent.CyclicBarrier(2);
        java.util.concurrent.Callable<Boolean> review = () -> {
            start.await(10, java.util.concurrent.TimeUnit.SECONDS);
            try {
                assertEquals(com.pandora.server.schema.LiaisonStatus.REJECTED,
                        liaisons.review(founder, customerId, pending.id(), request).status());
                return true;
            } catch (com.pandora.server.services.shared.ApiException error) {
                assertEquals("该对接记录已处理", error.getMessage());
                return false;
            }
        };
        var executor = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            var first = executor.submit(review);
            var second = executor.submit(review);
            assertTrue(first.get(20, java.util.concurrent.TimeUnit.SECONDS)
                    != second.get(20, java.util.concurrent.TimeUnit.SECONDS));
        } finally {
            executor.shutdownNow();
        }
        assertEquals(1, jdbc.queryForObject("select count(*) from notification where target_type='CUSTOMER_LIAISON'"
                + " and target_id=? and event_type='CUSTOMER_LIAISON_REJECTED'", Integer.class, pending.id()));
        assertEquals(1, jdbc.queryForObject("select count(*) from business_audit_log where target_id=?"
                + " and actor_user_id=? and action_code='CUSTOMER_LIAISON_REVIEW' and success=true",
                Integer.class, customerId, founder.id()));
        assertEquals(1, jdbc.queryForObject("select count(*) from business_audit_log where target_id=?"
                + " and actor_user_id=? and action_code='CUSTOMER_LIAISON_REVIEW' and success=false",
                Integer.class, customerId, founder.id()));
        assertThrows(com.pandora.server.services.shared.ApiException.class,
                () -> liaisons.review(founder, customerId, pending.id(), request));
        assertThrows(com.pandora.server.services.shared.BusinessException.class,
                () -> liaisons.review(employee, customerId, pending.id(), request));
        assertEquals(3, jdbc.queryForObject("select count(*) from business_audit_log where target_id=?"
                + " and action_code='CUSTOMER_LIAISON_REVIEW' and success=false",
                Integer.class, customerId));
    }

    @Test
    @DisplayName("追加创建：权限、作者、字段边界与持久化回显")
    void createPersistsAndEchoes() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact unrelated = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "追加客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        Instant liaisonAt = Instant.parse("2026-10-01T09:08:07.006Z");

        CustomerDtos.LiaisonItem created = liaisons.create(founder, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(liaisonAt, "  新增正文  "));
        assertTrue(created.id() > 0);
        assertEquals(customerId, created.customerId());
        assertEquals(founder.id(), created.authorUserId());
        assertEquals(authorName(founder.id()), created.authorName());
        assertEquals(liaisonAt, created.liaisonAt());
        assertEquals("新增正文", created.content());
        assertEquals(com.pandora.server.schema.LiaisonStatus.APPROVED, created.status());
        assertEquals(founder.id(), created.reviewerUserId());
        assertTrue(created.reviewedAt() != null);
        assertEquals(null, created.reviewComment());
        assertEquals(0, jdbc.queryForObject("select count(*) from notification"
                + " where target_type='CUSTOMER_LIAISON' and target_id=?", Integer.class, created.id()));
        assertEquals(List.of("CUSTOMER_LIAISON_CREATE"), jdbc.queryForList("select action_code"
                + " from business_audit_log where target_id=? and actor_user_id=?"
                + " and action_code in ('CUSTOMER_LIAISON_CREATE','CUSTOMER_LIAISON_REVIEW')",
                String.class, customerId, founder.id()));

        // 作者来自认证操作者；服务层没有客户端作者字段可伪造。
        CustomerDtos.LiaisonItem authored = liaisons.create(employee, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(liaisonAt.plusSeconds(1), "员工正文"));
        assertEquals(employee.id(), authored.authorUserId());
        assertEquals(authorName(employee.id()), authored.authorName());
        assertEquals(com.pandora.server.schema.LiaisonStatus.PENDING, authored.status());
        assertEquals(null, authored.reviewerUserId());
        assertEquals(null, authored.reviewedAt());

        // 权限：无关系的员工不可新增，存在性不外泄。
        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> liaisons.create(unrelated, customerId,
                        new CustomerDtos.CustomerLiaisonCreateRequest(liaisonAt, "越权")));
        assertEquals(403, forbidden.status());

        // 字段边界：内容空、超 4000 码点、时间为空均拒绝。
        assertThrows(BusinessException.class, () -> liaisons.create(founder, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(liaisonAt, "   ")));
        assertThrows(BusinessException.class, () -> liaisons.create(founder, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(liaisonAt, "x".repeat(4001))));
        assertThrows(BusinessException.class, () -> liaisons.create(founder, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(null, "缺时间")));

        // 持久化事实：两条新增行按时间倒序读回，正文完整。
        PageResult<CustomerDtos.LiaisonItem> page = liaisons.page(founder, customerId, 0, 20);
        assertEquals(2, page.total());
        assertEquals(authored.id(), page.items().get(0).id());
        assertEquals(created.id(), page.items().get(1).id());
        assertEquals("员工正文", page.items().get(0).content());
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private long insert(long customerId, long authorUserId, Instant at, String content) {
        jdbc.update("insert into liaison(customer_id, author_user_id, liaison_at, content) "
                        + "values (?,?,?,?)",
                customerId, authorUserId, Timestamp.from(at), content);
        return jdbc.queryForObject(
                "select id from liaison where customer_id=? order by id desc limit 1",
                Long.class, customerId);
    }

    private String authorName(long userId) {
        return jdbc.queryForObject("select real_name from app_user where user_id=?",
                String.class, userId);
    }

    private static CustomerDtos.LiaisonItem itemFor(PageResult<CustomerDtos.LiaisonItem> page,
                                                     long authorUserId) {
        return page.items().stream()
                .filter(item -> item.authorUserId() == authorUserId)
                .findFirst().orElseThrow();
    }

    private long count(String table) {
        return jdbc.queryForObject("select count(*) from " + table, Long.class);
    }
}
