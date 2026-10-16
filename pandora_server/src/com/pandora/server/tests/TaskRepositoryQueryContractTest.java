package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.lang.reflect.Method;
import java.util.List;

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
        assertTrue(order.contains("t.endTime ASC"), "② 结束时间近者先");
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
