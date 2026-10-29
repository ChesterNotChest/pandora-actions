package com.pandora.server.tests;

import com.pandora.server.repositories.TaskUserRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.jpa.repository.Query;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务—用户仓储的窄守卫：本人关联任务必须复用任务查询的四项排序键，
 * 且数据访问层不重新长出物理删除能力。
 *
 * <p>守不住的是：JPQL 能否被数据库执行、结果是否真按此排序 —— 本机没有数据库。
 * 因此断言的是「查询文本里有什么」，与 {@link TaskRepositoryQueryContractTest} 同一分寸。
 */
class TaskUserRepositoryContractTest {

    @Test
    @DisplayName("左下本人关联任务复用四项排序键，不另立第二套顺序")
    void assignedTaskQueriesReuseTaskOrdering() {
        List<String> queries = assignedTaskQueries();

        assertFalse(queries.isEmpty(), "本人关联任务的查询应当存在");
        assertEquals(2, queries.size(), "无限制与按创建者收窄两种查询都要有");
        for (String query : queries) {
            assertTrue(query.contains("t.effectiveEndTime ASC"), "结束时间近者先：" + query);
            assertTrue(query.contains("t.createdTime DESC"), "创建时间新者先：" + query);
            assertTrue(query.contains("t.id ASC"), "id 兜底：" + query);
            assertTrue(query.contains("t.status = :firstStatus"), "进行中先于其它状态：" + query);
        }
    }

    @Test
    @DisplayName("右上公司十大任务只取进行中，按截止时间与 id 排序")
    void upcomingHomeQueriesFilterStatusBeforeOrderingByDeadline() {
        List<String> queries = upcomingHomeQueries();

        assertEquals(2, queries.size(), "无限制与按创建者收窄两种查询都要有");
        String statusFilter = "t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS";
        for (String query : queries) {
            assertTrue(query.contains(statusFilter),
                    "只取进行中，且在 SQL 内过滤：" + query);
            int statusAt = query.indexOf(statusFilter);
            int orderAt = query.indexOf("ORDER BY t.effectiveEndTime ASC, t.id ASC");
            assertTrue(statusAt >= 0 && statusAt < orderAt,
                    "状态过滤必须在排序之前：" + query);
            assertTrue(query.contains("t.effectiveEndTime >= :from"),
                    "今天零点起的日期边界用对外截止，全天任务不被原始时刻提前排除：" + query);
            assertTrue(query.contains("ORDER BY t.effectiveEndTime ASC, t.id ASC"),
                    "截止时间升序、id 兜底：" + query);
            assertTrue(query.contains("tu.userId = :userId"), "只查本人关联：" + query);
            assertTrue(query.contains("tu.disabled = false"), "只认有效关联：" + query);
            assertTrue(query.contains("t.disabled = false"), "排除逻辑删除：" + query);
            assertFalse(query.contains("firstStatus"), "不套用左下进行中优先的四键排序：" + query);
        }
        assertTrue(queries.stream().anyMatch(query -> query.contains("t.creatorId IN :creatorIds")),
                "按创建者收窄的查看范围仍在同一 SQL 内");
    }

    @Test
    @DisplayName("集合查询只读有效关系与未删除任务")
    void assignedTaskQueriesExcludeDisabledRows() {
        List<String> queries = Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                .map(method -> method.getAnnotation(Query.class))
                .filter(query -> query != null)
                .map(Query::value)
                .filter(text -> text.contains("SELECT t FROM Task t"))
                .toList();

        for (String query : queries) {
            assertTrue(query.contains("t.disabled = false"), "任务未逻辑删除：" + query);
            assertTrue(query.contains("tu.disabled = false"), "关系未失效：" + query);
        }
    }

    @Test
    @DisplayName("数据访问层不提供物理删除能力")
    void repositoryExposesNoPhysicalDelete() {
        List<String> exposed = Arrays.stream(TaskUserRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("delete")),
                "关系表只做逻辑删除：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "同上：" + exposed);
    }

    /** 左下「本人关联任务」的查询：带状态优先级的四键排序。 */
    private static List<String> assignedTaskQueries() {
        return Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                .map(method -> method.getAnnotation(Query.class))
                .filter(query -> query != null)
                .map(Query::value)
                .filter(text -> text.contains("SELECT t FROM Task t"))
                .filter(text -> text.contains("ORDER BY CASE"))
                .toList();
    }

    /** 右上「公司十大任务」的查询：只按截止时间与 id 排序。 */
    private static List<String> upcomingHomeQueries() {
        return Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                .map(method -> method.getAnnotation(Query.class))
                .filter(query -> query != null)
                .map(Query::value)
                .filter(text -> text.contains("SELECT t FROM Task t"))
                .filter(text -> text.contains("ORDER BY t.effectiveEndTime ASC, t.id ASC"))
                .toList();
    }
}
