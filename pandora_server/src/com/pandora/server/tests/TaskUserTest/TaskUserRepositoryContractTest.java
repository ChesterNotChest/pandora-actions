package com.pandora.server.tests.TaskUserTest;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskUser;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;

import java.lang.reflect.Method;
import java.time.Instant;
import java.util.Arrays;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskArchiveSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.TaskStatus;

/**
 * 任务—用户仓储的窄守卫。
 *
 * <p>当前合同把全部 {@link Task} getter 收在同一个 {@link TaskRepository}；关系仓储
 * 只负责 {@link TaskUser} 关系行的读写，不再承载“本人关联任务”等任务实体查询。
 * {@code task_user.disabled} 仍表达关系自身的失效，重新关联仍复活同一行，不引入物理删除。
 *
 * <p>本测试只读方法/注解与查询文本，不启动数据库；查询能否执行与排序结果不在本测试
 * 的证明范围内。
 */
public class TaskUserRepositoryContractTest {

    @Test
    @DisplayName("Task getter 全部位于 TaskRepository，关系仓储不再返回任务实体")
    void taskGettersLiveInTaskRepository() {
        for (Method method : TaskUserRepository.class.getDeclaredMethods()) {
            String generic = method.getGenericReturnType().getTypeName();
            assertFalse(generic.contains("requests.TaskListRow"),
                    method.getName() + " 不得返回任务摘要投影：" + generic);
            assertFalse(generic.contains("requests.TaskArchiveSnapshot"),
                    method.getName() + " 不得返回任务归档投影：" + generic);
            assertFalse(generic.equals("com.pandora.server.schema.Task"),
                    method.getName() + " 不得返回可写 Task 实体：" + generic);

            Query query = method.getAnnotation(Query.class);
            if (query != null) {
                assertFalse(query.value().contains("SELECT t FROM Task"),
                        method.getName() + " 仍从关系仓储读取任务：" + query.value());
            }
        }

        Set<String> taskRepositoryMethods = Arrays.stream(TaskRepository.class.getMethods())
                .map(Method::getName)
                .collect(java.util.stream.Collectors.toSet());
        for (String required : List.of(
                "findSummaryRowsFiltered", "findAssignedRowsFiltered",
                "findUpcomingAssignedRowsFiltered", "findArchivedSnapshotById",
                "findArchivedSnapshots", "findArchivedSummaryRows", "countArchived")) {
            assertTrue(taskRepositoryMethods.contains(required),
                    "任务 getter 必须集中在 TaskRepository：" + required);
        }

        for (String retired : List.of(
                "findAssignedTasks", "findUpcomingAssignedTasks",
                "findSummariesForVisibilityOrderedBy", "findSummariesForVisibilityFilteredOrderedBy")) {
            assertFalse(taskRepositoryMethods.contains(retired),
                    "已退休的任务查询不得以旧名字复活：" + retired);
            assertFalse(Arrays.stream(TaskUserRepository.class.getMethods())
                            .anyMatch(method -> method.getName().equals(retired)),
                    "任务查询不得留在关系仓储：" + retired);
        }
    }

    @Test
    @DisplayName("关系仓储的显式 JPQL 只读写 TaskUser，不复制任务可见范围")
    void relationQueriesStayOnTaskUser() {
        for (Method method : TaskUserRepository.class.getDeclaredMethods()) {
            Query query = method.getAnnotation(Query.class);
            if (query == null) {
                continue;
            }
            String text = query.value();
            // 部门归档清序按已批准的 B 4.7 设计以部门定位任务集合；这是唯一允许
            // 读取任务归属列的 task_user 查询，不复制查看/维护谓词。
            if (method.getName().equals("clearDisplayOrdersForDepartment")) {
                assertTrue(text.contains("tu.") && text.contains("t.departmentId"),
                        "部门归档清序只按 departmentId 定位：" + text);
                continue;
            }
            assertTrue(text.contains("TaskUser") || text.contains("tu."),
                    method.getName() + " 必须只访问 task_user：" + text);
            assertFalse(text.contains("FROM Task t") || text.contains("SELECT t FROM Task"),
                    method.getName() + " 不得查询任务表：" + text);
            assertFalse(text.contains("t.departmentId") || text.contains("t.responsibleUserId"),
                    method.getName() + " 不得复制任务可见/维护谓词：" + text);
            assertFalse(containsTaskDisabled(text),
                    method.getName() + " 不得读取任务表删除标记：" + text);
        }
    }

    @Test
    @DisplayName("task_user.disabled 保留，失效与复活仍走同一关系行")
    void relationOwnDisabledFlagRemains() {
        Set<String> fields = Arrays.stream(TaskUser.class.getDeclaredFields())
                .map(java.lang.reflect.Field::getName)
                .collect(java.util.stream.Collectors.toSet());
        assertTrue(fields.contains("disabled"),
                "task_user 自身的 disabled 不属于任务独立删除退役");

        Set<String> methods = Arrays.stream(TaskUser.class.getDeclaredMethods())
                .map(Method::getName)
                .collect(java.util.stream.Collectors.toSet());
        assertTrue(methods.containsAll(Set.of("disable", "enable", "isDisabled")),
                "关系失效与复活仍由同一行的 disabled 标记表达：" + methods);
        assertFalse(methods.stream().anyMatch(name -> name.startsWith("delete")),
                "关系实体不得提供物理删除方法：" + methods);

        assertTrue(Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("findByTaskIdAndDisabledFalseOrderByIdAsc")),
                "任务端仍按有效关系读取");
        assertTrue(Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("findByUserIdAndDisabledFalseOrderByIdAsc")),
                "用户端仍按有效关系读取");
        assertTrue(Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName()
                                .equals("findByUserIdAndDisplayOrderIsNotNullAndDisabledFalseOrderByDisplayOrderAsc")),
                "个人名单仍只认有效关系");
        assertTrue(Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("findByTaskIdOrderByIdAsc")),
                "整组替换仍读取包含失效行的完整关系集合");

        Query setDisplayOrder = Arrays.stream(TaskUserRepository.class.getDeclaredMethods())
                .filter(method -> method.getName().equals("setDisplayOrder"))
                .findFirst().orElseThrow().getAnnotation(Query.class);
        assertNotNull(setDisplayOrder, "展示顺序写入必须是显式条件更新");
        assertTrue(setDisplayOrder.value().contains("tu.disabled = false"),
                "只有有效关系才能入选个人名单：" + setDisplayOrder.value());
    }

    @Test
    @DisplayName("本人关联与首页任务查询移到 TaskRepository 后仍保留当前过滤与排序")
    void assignedAndUpcomingTaskQueriesKeepTheirGuards() throws Exception {
        Query assigned = TaskRepository.class.getMethod("findAssignedRowsFiltered",
                Collection.class, com.pandora.server.schema.TaskStatus.class,
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class,
                Integer.class, Collection.class, Long.class, Pageable.class).getAnnotation(Query.class);
        assertNotNull(assigned, "本人关联摘要必须是 TaskRepository 的显式 JPQL");
        for (String text : List.of(assigned.value(), assigned.countQuery())) {
            assertTrue(text.contains(TaskRepository.ACTIVE_DEPARTMENT),
                    "先排除归档任务：" + text);
            assertTrue(text.contains(TaskRepository.VISIBILITY_FILTER),
                    "复用当前查看锚点：" + text);
            assertTrue(text.contains("disabled = false"),
                    "只认有效关系：" + text);
            assertFalse(containsTaskDisabled(text),
                    "不得恢复任务表删除标记：" + text);
            assertFalse(text.contains("t.creatorId IN :creatorIds"),
                    "不得恢复历史创建人可见范围：" + text);
        }
        assertTrue(assigned.value().contains(TaskRepository.ORDER_BY),
                "本人关联仍按原四键排序");
        assertFalse(assigned.countQuery().contains("ORDER BY"),
                "countQuery 只数同一过滤集合");

        Query upcoming = TaskRepository.class.getMethod("findUpcomingAssignedRowsFiltered",
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class,
                Integer.class, Collection.class, Long.class, Instant.class, Pageable.class)
                .getAnnotation(Query.class);
        assertNotNull(upcoming, "首页关联查询必须是 TaskRepository 的显式 JPQL");
        assertTrue(upcoming.value().contains("t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS"),
                "首页只取进行中：" + upcoming.value());
        assertTrue(upcoming.value().contains("tuUp.disabled = false"),
                "首页只认有效关联：" + upcoming.value());
        assertTrue(upcoming.value().contains("ORDER BY t.effectiveEndTime ASC, t.id ASC"),
                "首页保持截止时间升序、id 兜底：" + upcoming.value());
        assertFalse(upcoming.value().contains("firstStatus"),
                "首页不套用列表的状态优先四键：" + upcoming.value());
        assertFalse(upcoming.value().contains("t.creatorId IN :creatorIds"),
                "首页不恢复历史创建人可见范围：" + upcoming.value());
        assertFalse(containsTaskDisabled(upcoming.value()),
                "首页不得恢复任务表删除标记：" + upcoming.value());
    }

    @Test
    @DisplayName("关系仓储不提供物理删除能力")
    void repositoryExposesNoPhysicalDelete() {
        List<String> exposed = Arrays.stream(TaskUserRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("delete")),
                "关系表只做逻辑失效，仓储不得暴露 delete：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "同上，remove 也算物理删除：" + exposed);
        assertFalse(exposed.stream().anyMatch(name -> name.equals("disableActiveByTaskId")
                        || name.equals("disableActiveByUserId")),
                "任务关系不得保留独立删除/停用专用方法：" + exposed);
    }

    private static boolean containsTaskDisabled(String text) {
        return Pattern.compile("(?<![A-Za-z0-9_])t\\.disabled\\b").matcher(text).find();
    }
}
