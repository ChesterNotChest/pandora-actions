package com.pandora.server.tests;

import com.pandora.server.repositories.UserTeamRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户—团队仓储的窄守卫：不提供物理删除，且两个方向的读取都以行标识稳定排序。
 */
class UserTeamRepositoryContractTest {

    @Test
    @DisplayName("数据访问层不提供物理删除能力")
    void repositoryExposesNoPhysicalDelete() {
        List<String> exposed = Arrays.stream(UserTeamRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("delete")),
                "关系表只做逻辑删除：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "同上：" + exposed);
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
