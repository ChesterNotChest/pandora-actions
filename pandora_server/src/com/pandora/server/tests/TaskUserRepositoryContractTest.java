package com.pandora.server.tests;

import com.pandora.server.repositories.TaskUserRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.jpa.repository.Query;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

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
    @DisplayName("本人关联任务复用四项排序键，不另立第二套顺序")
    void assignedTaskQueriesReuseTaskOrdering() {
        List<String> queries = Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                .map(method -> method.getAnnotation(Query.class))
                .filter(query -> query != null)
                .map(Query::value)
                .filter(text -> text.contains("SELECT t FROM Task t"))
                .toList();

        assertFalse(queries.isEmpty(), "本人关联任务的查询应当存在");
        assertTrue(queries.size() >= 2, "无限制与按创建者收窄两种查询都要有");
        for (String query : queries) {
            assertTrue(query.contains("t.endTime ASC"), "结束时间近者先：" + query);
            assertTrue(query.contains("t.createdTime DESC"), "创建时间新者先：" + query);
            assertTrue(query.contains("t.id ASC"), "id 兜底：" + query);
            assertTrue(query.contains("t.status = :firstStatus"), "进行中先于其它状态：" + query);
        }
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
}
