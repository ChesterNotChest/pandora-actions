package com.pandora.server.tests;

import com.pandora.server.repositories.UserTeamRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户—团队仓储的窄守卫：只暴露按两端标识删除有效关系行的单个物理删除接口，
 * 且两个方向的读取都以行标识稳定排序。
 */
class UserTeamRepositoryContractTest {

    @Test
    @DisplayName("数据访问层只暴露按用户与团队标识删除的窄物理删除接口")
    void repositoryExposesOnlyNarrowPhysicalDelete() {
        List<Method> deletes = Arrays.stream(UserTeamRepository.class.getMethods())
                .filter(method -> method.getName().startsWith("delete"))
                .toList();
        List<String> exposed = Arrays.stream(UserTeamRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertEquals(List.of("deleteActiveByUserIdAndTeamId"),
                deletes.stream().map(Method::getName).toList(),
                "只允许 user_team 的窄删除接口：" + exposed);
        Method delete = deletes.get(0);
        assertEquals(int.class, delete.getReturnType(), "删除须以影响行数报告是否存在");
        assertArrayEquals(new Class<?>[]{Long.class, Integer.class},
                delete.getParameterTypes());
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "不提供 remove 式物理删除：" + exposed);
    }

    @Test
    @DisplayName("两个方向的集合读取都带稳定排序")
    void bothDirectionsHaveStableOrdering() {
        List<String> names = Arrays.stream(UserTeamRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(names.contains("findByTeamIdAndDisabledFalseOrderByIdAsc"));
        assertTrue(names.contains("findByUserIdAndDisabledFalseOrderByIdAsc"));
    }
}
