package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.schema.TaskStatus;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;

import java.lang.reflect.Method;
import java.time.Instant;
import java.util.Collection;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 对仓储查询文本与暴露面的窄守卫。
 *
 * <h2>它守的是什么、守不住什么</h2>
 *
 * <p><b>守</b>：排序口径的四项比较键不会在后续「简化查询」时被悄悄删掉一项；
 * 数据访问层不会重新长出物理删除能力。这两条都是能在评审中看着像小事、
 * 却直接违反要求（排序须四项可比、实体表只做逻辑删除）的改动。
 *
 * <p><b>守不住</b>：JPQL 本身能否被数据库执行、结果是否真按此排序 ——
 * 本机没有数据库，这条差距写在变更 design 的风险里，不靠本测试假装覆盖。
 * 因此本测试断言的是「查询文本里有什么」，而不是「查询结果是什么」。
 */
class TaskRepositoryQueryContractTest {

    @Test
    @DisplayName("排序口径含四项比较键，且不含优先级")
    void orderByCarriesAllFourComparisonKeys() {
        String order = TaskRepository.ORDER_BY;

        assertTrue(order.contains("t.status = :firstStatus"), "① 进行中先于已关闭");
        assertTrue(order.contains("t.effectiveEndTime ASC"), "② 结束时间近者先");
        assertTrue(order.contains("t.createdTime DESC"), "③ 创建时间新者先");
        assertTrue(order.contains("t.id ASC"), "④ id 兜底，使两次查询顺序一致");
        assertFalse(order.toLowerCase().contains("priority"), "排序不使用优先级");
    }

    @Test
    @DisplayName("集合查询排除已逻辑删除的记录")
    void collectionQueryExcludesLogicallyDeletedRows() {
        assertTrue(TaskRepository.FILTER.contains("t.disabled = false"));
    }

    @Test
    @DisplayName("可见范围在 SQL 内合并创建者与有效关联人，countQuery 使用同一过滤")
    void visibilityQueryCombinesCreatorAndActiveAssociationInSql() throws Exception {
        Method method = TaskRepository.class.getMethod("findSummariesForVisibilityOrderedBy",
                Collection.class, TaskStatus.class, Collection.class, Collection.class, Pageable.class);
        Query query = method.getAnnotation(Query.class);

        assertNotNull(query, "可见范围查询必须是显式 JPQL，不能退回取回后内存裁剪");
        for (String text : List.of(query.value(), query.countQuery())) {
            assertTrue(text.contains("t.creatorId IN :creatorIds"), "创建者一侧：" + text);
            assertTrue(text.contains("tu.userId IN :associatedUserIds"), "关联人一侧：" + text);
            assertTrue(text.contains("tu.disabled = false"), "只认有效关联：" + text);
            assertTrue(text.contains("OR"), "两侧取并集：" + text);
        }
        assertTrue(query.value().contains("t.effectiveEndTime ASC"), "排序仍复用任务口径");
        assertTrue(query.value().contains("t.createdTime DESC"), "排序仍复用任务口径");
        assertTrue(query.value().contains("t.id ASC"), "排序仍复用任务口径");
    }

    @Test
    @DisplayName("带筛选的可见范围查询同时包含 keyword/range 与同一 countQuery")
    void filteredVisibilityQueryCarriesKeywordAndRange() throws Exception {
        Method method = TaskRepository.class.getMethod(
                "findSummariesForVisibilityFilteredOrderedBy",
                Collection.class, TaskStatus.class, Collection.class, Collection.class,
                String.class, Instant.class, Instant.class, Pageable.class);
        Query query = method.getAnnotation(Query.class);

        assertNotNull(query, "筛选查询必须是显式 JPQL");
        for (String text : List.of(query.value(), query.countQuery())) {
            assertTrue(text.contains("t.disabled = false"), "逻辑删除：" + text);
            assertTrue(text.contains("LOCATE(LOWER(:keyword), LOWER(t.name))"), "名称：" + text);
            assertTrue(text.contains("LOCATE(LOWER(:keyword), LOWER(t.detail))"), "详情：" + text);
            assertTrue(text.contains("t.startTime <= :rangeEnd"), "闭区间起点：" + text);
            assertTrue(text.contains("t.endTime >= :rangeStart"), "闭区间终点：" + text);
            assertFalse(text.contains("creatorName"), "不搜索创建人姓名：" + text);
        }
        assertTrue(query.value().contains("t.creatorId IN :creatorIds"), "保留创建者可见范围");
        assertTrue(query.value().contains("tu.userId IN :associatedUserIds"), "保留关联人可见范围");
        assertTrue(query.value().contains("t.effectiveEndTime ASC"), "保留既有排序");
        assertTrue(query.value().contains("t.id ASC"), "保留 id 兜底");
    }

    @Test
    @DisplayName("仅本人关联的过滤与可见范围、关键词、日期同一条查询，countQuery 一致")
    void associatedOnlyFilterNarrowsVisibilityInSql() throws Exception {
        Method method = TaskRepository.class.getMethod("findSummaryRowsFiltered",
                Collection.class, TaskStatus.class, String.class, Instant.class, Instant.class,
                Instant.class, Instant.class,
                boolean.class, Collection.class, Collection.class, boolean.class,
                boolean.class, String.class, Long.class,
                Pageable.class);
        Query query = method.getAnnotation(Query.class);

        assertNotNull(query, "摘要查询必须是显式 JPQL");
        for (String text : List.of(query.value(), query.countQuery())) {
            assertTrue(text.contains(":associatedOnly = false"), "默认不收窄：" + text);
            assertTrue(text.contains(":mineOnly = false"), "默认不收窄我的任务：" + text);
            assertTrue(text.contains(":eventType IS NULL"), "默认不限事件类型：" + text);
            assertTrue(text.contains("t.creatorId = :actorId"), "我的任务包含我创建的：" + text);
            assertTrue(text.contains("tu3.userId = :actorId"), "我的任务包含我有效关联的：" + text);
            assertTrue(text.contains("tu3.disabled = false"), "只认有效关联：" + text);
            assertTrue(text.contains("tu2.userId = :actorId"), "只认本人关联：" + text);
            assertTrue(text.contains("tu2.disabled = false"), "只认有效关联：" + text);
            assertTrue(text.contains("t.creatorId IN :creatorIds"), "保留创建者可见范围：" + text);
            assertTrue(text.contains("tu.userId IN :associatedUserIds"), "保留关联人可见范围：" + text);
        }
        assertTrue(query.value().contains("t.effectiveEndTime ASC"), "保留既有排序");
        assertTrue(query.value().contains("t.id ASC"), "保留 id 兜底");
        for (String text : List.of(query.value(), query.countQuery())) {
            assertTrue(text.contains("t.allDay = true AND t.startTime < :rangeDayEndExclusive"),
                    "全天任务按业务日边界过滤：" + text);
            assertTrue(text.contains("AND t.endTime >= :rangeDayStart"),
                    "全天任务日界下端与 count 同一谓词：" + text);
            assertTrue(text.contains("t.allDay = false AND t.startTime <= :rangeEnd"),
                    "非全天任务仍按原时刻闭区间：" + text);
        }
    }

    @Test
    @DisplayName("我的任务与事件类型片段不排除本人创建且关联的任务，也不新增存储列")
    void mineOnlyAndEventTypeFragmentsStayWithinVisibility() throws Exception {
        String associatedOnly = TaskRepository.ASSOCIATED_ONLY_FILTER;
        String mineOnly = TaskRepository.MINE_ONLY_FILTER;
        String eventType = TaskRepository.EVENT_TYPE_FILTER;

        assertFalse(associatedOnly.contains("t.creatorId <> :actorId"),
                "associatedOnly 不得排除创建且关联的本人任务：" + associatedOnly);
        assertTrue(mineOnly.contains("t.creatorId = :actorId"), "我的任务包含我创建的：" + mineOnly);
        assertTrue(mineOnly.contains("tu3.userId = :actorId")
                        && mineOnly.contains("tu3.disabled = false"),
                "我的任务按我的有效关联取并集：" + mineOnly);
        assertTrue(eventType.contains(":eventType = 'PERSONAL' AND t.creatorId = :actorId"),
                "个人事件按创建者派生：" + eventType);
        assertTrue(eventType.contains(":eventType = 'COMPANY' AND t.creatorId <> :actorId"),
                "公司事件按创建者派生：" + eventType);
    }

    @Test
    @DisplayName("四条摘要查询的 value 与 countQuery 都包含我的任务与事件类型片段且排序不变")
    void allSummaryQueriesCarryMineAndEventTypeFragments() throws Exception {
        List<Method> queries = List.of(
                method("findSummaryRowsFiltered",
                        Collection.class, TaskStatus.class, String.class, Instant.class,
                        Instant.class, Instant.class, Instant.class,
                        boolean.class, Collection.class, Collection.class, boolean.class,
                        boolean.class, String.class, Long.class, Pageable.class),
                method("findSummaryRowsWithPeopleFiltered",
                        Collection.class, TaskStatus.class, String.class, Collection.class,
                        Instant.class, Instant.class, Instant.class, Instant.class,
                        boolean.class, Collection.class, Collection.class, boolean.class,
                        boolean.class, String.class, Long.class, Pageable.class),
                method("findSummaryRowsForTargetFiltered",
                        Collection.class, TaskStatus.class, String.class, Instant.class,
                        Instant.class, Instant.class, Instant.class,
                        boolean.class, Collection.class, Collection.class, Long.class,
                        boolean.class, String.class, Long.class, Pageable.class),
                method("findSummaryRowsWithPeopleForTargetFiltered",
                        Collection.class, TaskStatus.class, String.class, Collection.class,
                        Instant.class, Instant.class, Instant.class, Instant.class,
                        boolean.class, Collection.class, Collection.class, Long.class,
                        boolean.class, String.class, Long.class, Pageable.class));

        for (Method method : queries) {
            Query query = method.getAnnotation(Query.class);
            assertNotNull(query, method.getName() + " 必须有显式 JPQL");
            for (String text : List.of(query.value(), query.countQuery())) {
                assertTrue(text.contains(TaskRepository.MINE_ONLY_FILTER),
                        method.getName() + " 缺少我的任务片段：" + text);
                assertTrue(text.contains(TaskRepository.EVENT_TYPE_FILTER),
                        method.getName() + " 缺少事件类型片段：" + text);
                assertTrue(text.contains("LOCATE(LOWER(:keyword), LOWER(t.name))"),
                        method.getName() + " 丢失关键词过滤：" + text);
                assertTrue(text.contains("t.startTime <= :rangeEnd"),
                        method.getName() + " 丢失日期交集：" + text);
                assertTrue(text.contains("t.disabled = false"),
                        method.getName() + " 丢失逻辑删除条件：" + text);
            }
            assertTrue(query.value().contains("t.effectiveEndTime ASC"),
                    method.getName() + " 排序键被改动");
            assertTrue(query.value().contains("t.createdTime DESC"),
                    method.getName() + " 排序键被改动");
            assertTrue(query.value().contains("t.id ASC"),
                    method.getName() + " 排序键被改动");
        }
    }

    private static Method method(String name, Class<?>... types) throws NoSuchMethodException {
        return TaskRepository.class.getMethod(name, types);
    }

    @Test
    @DisplayName("数据访问层不提供物理删除能力")
    void repositoryExposesNoPhysicalDelete() {
        List<String> exposed = java.util.Arrays.stream(TaskRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("delete")),
                "实体表只做逻辑删除，仓储不得暴露 delete：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "同上，remove 也算物理删除：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("deleteAll")),
                "同上：" + exposed);
    }
}
