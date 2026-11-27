package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.lang.reflect.Method;
import java.time.Instant;
import java.util.Arrays;
import java.util.Collection;
import java.util.List;
import java.util.Set;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.requests.TaskArchiveSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.User;

/**
 * 任务仓储查询的窄守卫。
 *
 * <h2>守什么、守不住什么</h2>
 *
 * <p><b>守</b>：新模型下普通 getter 与管理员归档 getter 共用同一个 TaskRepository、
 * 但查询范围互斥；普通 getter 不读取已退役的 {@code task.disabled}，归档 getter 只
 * 返回只读投影；可见范围不再把历史创建人当作锚点；关键词、日期、状态、目标人员与
 * 我的任务在同一条 JPQL 内 AND，{@code countQuery} 复用同一谓词；原四键排序仍在；
 * 个人置顶只在显式 {@code personalOrder} 的个人列表生效；仓储不重新长出物理删除。
 *
 * <p><b>守不住</b>：JPQL 能否被数据库执行、结果是否真按此排序 —— 本测试只读注解与
 * 查询文本，不启动数据库，也不把当前查询字符串当成业务 SQL 执行证据。
 */
public class TaskRepositoryQueryContractTest {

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
    @DisplayName("Task 实体、仓储查询和方法名都不再依赖 task.disabled")
    void taskQueriesHaveNoDisabledPredicate() {
        List<String> repositoryFragments = List.of(
                TaskRepository.ORDER_BY, TaskRepository.FILTER, TaskRepository.FILTERED,
                TaskRepository.KEYWORD_FILTER, TaskRepository.ALL_DAY_RANGE_FILTER,
                TaskRepository.VISIBILITY_FILTER, TaskRepository.ASSOCIATED_ONLY_FILTER,
                TaskRepository.MINE_ONLY_FILTER, TaskRepository.TARGET_USER_FILTER,
                TaskRepository.IDENTITY_FILTERS, TaskRepository.LIST_SELECT,
                TaskRepository.COUNT_SELECT);
        for (String fragment : repositoryFragments) {
            assertFalse(containsTaskDisabled(fragment),
                    "任务表没有独立删除列，查询不得过滤 t.disabled：" + fragment);
        }

        for (Method method : TaskRepository.class.getDeclaredMethods()) {
            assertFalse(method.getName().contains("DisabledFalse"),
                    "任务仓储不得保留 findByIdAndDisabledFalse* 旧命名：" + method.getName());
            Query query = method.getAnnotation(Query.class);
            if (query == null) {
                continue;
            }
            assertFalse(containsTaskDisabled(query.value()),
                    method.getName() + " 仍在读取 task.disabled：" + query.value());
            if (!query.countQuery().isEmpty()) {
                assertFalse(containsTaskDisabled(query.countQuery()),
                        method.getName() + " 的 countQuery 仍在读取 task.disabled：" + query.countQuery());
            }
        }

        Set<String> fields = Arrays.stream(Task.class.getDeclaredFields())
                .map(java.lang.reflect.Field::getName)
                .collect(java.util.stream.Collectors.toSet());
        assertFalse(fields.contains("disabled"), "Task 实体不得保留 disabled 字段");
        assertFalse(fields.contains("deleted"), "Task 实体不得以 deleted 变体恢复独立删除");
        assertFalse(Arrays.stream(Task.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("disable")
                                || method.getName().equals("isDisabled")
                                || method.getName().startsWith("delete")),
                "Task 实体不得保留独立删除方法");

        assertTrue(Arrays.stream(TaskStatus.values()).anyMatch(status -> status == TaskStatus.CLOSED),
                "CLOSED 仍是普通生命周期状态，不能从枚举中消失");
        assertTrue(TaskRepository.FILTER.contains("t.status IN :statuses"),
                "普通集合仍按调用方给出的状态集合过滤");
        assertFalse(TaskRepository.FILTER.toUpperCase(java.util.Locale.ROOT).contains("CLOSED"),
                "已完成不因独立删除而被普通查询排除，也不写成特殊删除状态");
    }

    @Test
    @DisplayName("普通 getter 排除派生归档，归档 getter 只返回只读投影")
    void normalAndArchiveGettersHaveDisjointScopes() {
        Set<String> archiveGetters = Set.of(
                "findArchivedSnapshotById", "findArchivedSnapshots",
                "countArchived", "findArchivedSummaryRows");

        for (Method method : TaskRepository.class.getDeclaredMethods()) {
            Query query = method.getAnnotation(Query.class);
            if (query == null) {
                continue;
            }
            String value = query.value();
            String countQuery = query.countQuery();
            String name = method.getName();

            if (archiveGetters.contains(name)) {
                assertTrue(value.contains(TaskRepository.ARCHIVED_DEPARTMENT),
                        name + " 必须只由已删除部门派生归档：" + value);
                assertFalse(value.contains(TaskRepository.ACTIVE_DEPARTMENT),
                        name + " 不得同时包含普通任务范围：" + value);
                if (!countQuery.isEmpty()) {
                    assertTrue(countQuery.contains(TaskRepository.ARCHIVED_DEPARTMENT),
                            name + " 的 countQuery 必须使用同一归档范围：" + countQuery);
                    assertFalse(countQuery.contains(TaskRepository.ACTIVE_DEPARTMENT),
                            name + " 的 countQuery 不得混入普通范围：" + countQuery);
                }
                assertArchiveGetterReturnsReadOnlyProjection(method);
            } else {
                assertFalse(value.contains(TaskRepository.ARCHIVED_DEPARTMENT),
                        name + " 普通 getter 不得读取归档部门任务：" + value);
                assertFalse(value.contains("RecordStatus.DISABLED"),
                        name + " 普通 getter 不得以 DISABLED 组织状态放行：" + value);
                if (!countQuery.isEmpty()) {
                    assertFalse(countQuery.contains(TaskRepository.ARCHIVED_DEPARTMENT),
                            name + " 的 countQuery 不得读取归档部门任务：" + countQuery);
                }
                if (name.equals("findSearchPeople")) {
                    assertTrue(value.contains("RecordStatus.ENABLED"),
                            "人员搜索只取有效部门下的有效关联：" + value);
                    assertTrue(value.contains("u.status = com.pandora.server.schema.AccountStatus.ENABLED"),
                            "人员搜索只取在职账号：" + value);
                } else {
                    assertTrue(value.contains(TaskRepository.ACTIVE_DEPARTMENT),
                            name + " 必须排除所属部门已逻辑删除的归档任务：" + value);
                }
            }
        }
    }

    @Test
    @DisplayName("筛选摘要查询的 value/countQuery 共用全部谓词，个人置顶不进入 count")
    void filteredSummaryUsesSamePredicatesForValueAndCount() throws Exception {
        Method method = TaskRepository.class.getMethod("findSummaryRowsFiltered",
                Collection.class, TaskStatus.class, String.class, boolean.class, Collection.class,
                Instant.class, Instant.class, Instant.class, Instant.class,
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class, Integer.class,
                Collection.class, Long.class, boolean.class, boolean.class, Long.class,
                boolean.class, boolean.class, Integer.class,
                Long.class, Long.class, boolean.class, Long.class, Pageable.class);
        Query query = method.getAnnotation(Query.class);

        assertNotNull(query, "筛选摘要查询必须是显式 JPQL，不能退回取回后内存裁剪");
        assertParamNames(method, "targetUserId", "targetAffiliationValid",
                "targetAboveDepartment", "targetDepartmentId");
        assertTrue(query.value().startsWith(TaskRepository.LIST_SELECT),
                "集合读取只取摘要投影：" + query.value());
        assertTrue(query.countQuery().startsWith(TaskRepository.COUNT_SELECT),
                "countQuery 与取页使用同一过滤集合：" + query.countQuery());
        for (String predicate : List.of(
                TaskRepository.KEYWORD_FILTER,
                TaskRepository.ALL_DAY_RANGE_FILTER,
                TaskRepository.VISIBILITY_FILTER,
                TaskRepository.ASSOCIATED_ONLY_FILTER,
                TaskRepository.MINE_ONLY_FILTER,
                TaskRepository.TARGET_USER_FILTER,
                TaskRepository.IDENTITY_FILTERS)) {
            assertTrue(query.value().contains(predicate),
                    "取页缺少过滤片段：" + predicate);
            assertTrue(query.countQuery().contains(predicate),
                    "countQuery 与取页谓词漂移：" + predicate);
        }
        assertTrue(query.value().contains(TaskPinRepository.PERSONAL_ORDER_BY),
                "显式个人列表在过滤之后、分页之前应用本人置顶");
        assertTrue(query.value().contains(TaskRepository.ORDER_KEYS),
                "个人置顶组内仍复用原四键");
        assertFalse(query.countQuery().contains("ORDER BY"),
                "countQuery 不承担排序，total 只数同一过滤集合");
    }

    @Test
    @DisplayName("我的任务/目标人员只按当前负责人与有效关联，不再使用历史创建人锚点")
    void mineOnlyAndTargetFiltersUseCurrentRelationAnchors() {
        String mine = TaskRepository.MINE_ONLY_FILTER;
        assertTrue(mine.contains("t.responsibleUserId = :actorId"),
                "我的任务包含当前负责人：" + mine);
        assertTrue(mine.contains("tuMine.disabled = false"),
                "我的任务只包含本人有效关联：" + mine);
        assertFalse(mine.contains("t.creatorId"),
                "历史创建人不再是我的任务入选依据：" + mine);

        String associated = TaskRepository.ASSOCIATED_ONLY_FILTER;
        assertTrue(associated.contains("tuOnly.userId = :actorId"),
                "associatedOnly 只按本人关系：" + associated);
        assertTrue(associated.contains("tuOnly.disabled = false"),
                "associatedOnly 只认有效关系：" + associated);
        assertFalse(associated.contains("t.creatorId"),
                "associatedOnly 不得恢复历史创建人旧口径：" + associated);

        String target = TaskRepository.TARGET_USER_FILTER;
        String association = TaskRepository.TARGET_ASSOCIATION_FILTER;
        assertTrue(target.contains(":targetUserId IS NULL"),
                "未提供目标人员时不额外收窄：" + target);
        assertTrue(target.contains(association),
                "目标人员过滤必须复用同一有效关联范围片段：" + target);
        assertTrue(association.contains(":targetAffiliationValid = true"),
                "目标人员当前必须具有有效组织归属：" + association);
        assertTrue(association.contains("tuTarget.userId = :targetUserId"),
                "目标人员过滤按有效 task_user 关联：" + association);
        assertTrue(association.contains("tuTarget.disabled = false"),
                "目标人员过滤只认有效关系：" + association);
        assertTrue(association.contains(":targetAboveDepartment = true"),
                "目标人员位于任务部门之上时按组织范围命中：" + association);
        assertTrue(association.contains("t.departmentId = :targetDepartmentId"),
                "普通目标人员只命中本人有效部门下的任务：" + association);
        assertFalse(association.contains("t.creatorId"),
                "目标人员是创建人但未有效关联时不得混入：" + association);
        assertFalse(association.contains("FROM User") || association.contains("FROM app_user")
                        || association.contains("User u"),
                "目标人员只消费 scope 参数与 task_user，不复制第二份用户实体：" + association);
        assertFalse(TaskRepository.VISIBILITY_FILTER.contains("t.creatorId IN :creatorIds"),
                "创建人不再提供任务查看锚点");
    }

    @Test
    @DisplayName("目标人员 scope 参数在列表与日期计数中使用同一有效关联片段")
    void targetScopeParametersAreSharedByListAndDateCount() throws Exception {
        Method list = TaskRepository.class.getMethod("findSummaryRowsFiltered",
                Collection.class, TaskStatus.class, String.class, boolean.class, Collection.class,
                Instant.class, Instant.class, Instant.class, Instant.class,
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class, Integer.class,
                Collection.class, Long.class, boolean.class, boolean.class, Long.class,
                boolean.class, boolean.class, Integer.class,
                Long.class, Long.class, boolean.class, Long.class, Pageable.class);
        Query listQuery = list.getAnnotation(Query.class);
        assertNotNull(listQuery, "目标人员列表必须是显式 JPQL");
        assertParamNames(list, "targetUserId", "targetAffiliationValid",
                "targetAboveDepartment", "targetDepartmentId");
        for (String text : List.of(listQuery.value(), listQuery.countQuery())) {
            assertTrue(text.contains(TaskRepository.TARGET_ASSOCIATION_FILTER),
                    "列表与 total 共用同一目标有效关联 scope：" + text);
            assertTrue(text.contains(TaskRepository.TARGET_USER_FILTER),
                    "列表在目标人员为空时保持原集合：" + text);
        }

        Method count = TaskRepository.class.getMethod("countTargetTasksInWindow",
                Collection.class, Long.class, boolean.class, boolean.class, Integer.class,
                Instant.class, Instant.class,
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class, Integer.class,
                Collection.class, Long.class);
        Query countQuery = count.getAnnotation(Query.class);
        assertNotNull(countQuery, "日期计数必须是显式 JPQL");
        assertParamNames(count, "targetUserId", "targetAffiliationValid",
                "targetAboveDepartment", "targetDepartmentId");
        assertTrue(countQuery.value().contains(TaskRepository.TARGET_ASSOCIATION_FILTER),
                "日期计数与列表共用同一目标有效关联片段：" + countQuery.value());
        assertTrue(countQuery.value().contains(TaskRepository.VISIBILITY_FILTER),
                "日期计数仍与查看范围 AND：" + countQuery.value());
        assertTrue(countQuery.value().contains(TaskRepository.ACTIVE_DEPARTMENT),
                "日期计数只计未归档任务：" + countQuery.value());
        assertFalse(containsTaskDisabled(countQuery.value()),
                "日期计数不得恢复任务表删除标记：" + countQuery.value());
    }

    @Test
    @DisplayName("个人置顶 SQL 保留显式开关，不伪造他人置顶")
    void personalPinOrderIsExplicitAndKeepsFourKeys() {
        String personal = TaskPinRepository.PERSONAL_ORDER_BY;

        assertTrue(personal.contains("CASE WHEN :personalOrder = true AND EXISTS"),
                "只有显式 personalOrder=true 才应用本人置顶：" + personal);
        assertTrue(personal.contains("p.userId = :pinActorId"),
                "只读取当前操作者自己的置顶：" + personal);
        assertTrue(personal.contains("p.disabled = false"),
                "失效置顶不参与排序：" + personal);
        assertTrue(personal.contains(TaskRepository.ORDER_KEYS),
                "置顶组内仍按原四键稳定排序：" + personal);
        assertFalse(personal.contains("t.creatorId"),
                "个人置顶排序不引入历史创建人准则：" + personal);
    }

    @Test
    @DisplayName("摘要、本人关联与首页查询保留过滤、count 与排序边界")
    void assignedAndUpcomingQueriesKeepCurrentFilters() throws Exception {
        Query assigned = TaskRepository.class.getMethod("findAssignedRowsFiltered",
                Collection.class, TaskStatus.class, boolean.class, boolean.class, boolean.class,
                boolean.class, boolean.class, Integer.class, Collection.class, Long.class,
                Pageable.class)
                .getAnnotation(Query.class);
        assertNotNull(assigned, "本人关联摘要查询必须是显式 JPQL");
        for (String text : List.of(assigned.value(), assigned.countQuery())) {
            assertTrue(text.contains(TaskRepository.ACTIVE_DEPARTMENT),
                    "本人关联查询先排除归档：" + text);
            assertTrue(text.contains(TaskRepository.VISIBILITY_FILTER),
                    "本人关联查询复用当前查看谓词：" + text);
            assertTrue(text.contains("disabled = false"),
                    "只认有效 task_user 关系：" + text);
            assertFalse(containsTaskDisabled(text),
                    "本人关联查询不得恢复任务表删除标记：" + text);
            assertFalse(text.contains("t.creatorId IN :creatorIds"),
                    "本人关联查询不得恢复创建人可见范围：" + text);
        }
        assertTrue(assigned.value().contains(TaskRepository.ORDER_BY),
                "本人关联查询保留四键排序");
        assertFalse(assigned.countQuery().contains("ORDER BY"),
                "本人关联 countQuery 不承担排序");

        Query upcoming = TaskRepository.class.getMethod("findUpcomingAssignedRowsFiltered",
                boolean.class, boolean.class, boolean.class, boolean.class, boolean.class, Integer.class,
                Collection.class, Long.class, Instant.class, Pageable.class)
                .getAnnotation(Query.class);
        assertNotNull(upcoming, "首页关联查询必须是显式 JPQL");
        assertTrue(upcoming.value().contains("t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS"),
                "首页只取进行中：" + upcoming.value());
        assertTrue(upcoming.value().contains(TaskRepository.ACTIVE_DEPARTMENT),
                "首页排除归档：" + upcoming.value());
        assertTrue(upcoming.value().contains("tuUp.disabled = false"),
                "首页只认有效关联：" + upcoming.value());
        assertTrue(upcoming.value().contains("t.effectiveEndTime >= :from"),
                "首页日期边界使用对外截止时刻：" + upcoming.value());
        assertTrue(upcoming.value().contains("ORDER BY t.effectiveEndTime ASC, t.id ASC"),
                "首页按截止时间升序、id 兜底：" + upcoming.value());
        assertFalse(upcoming.value().contains("firstStatus"),
                "首页不套用任务列表的状态优先四键：" + upcoming.value());
        assertFalse(upcoming.value().contains("t.creatorId IN :creatorIds"),
                "首页不恢复创建人可见范围：" + upcoming.value());
        assertFalse(containsTaskDisabled(upcoming.value()),
                "首页不得恢复任务表删除标记：" + upcoming.value());

        Query history = TaskRepository.class.getMethod("findHistoryTaskRows", String.class, Pageable.class)
                .getAnnotation(Query.class);
        assertNotNull(history, "任务历史普通读取必须走同仓储的显式查询");
        for (String text : List.of(history.value(), history.countQuery())) {
            assertTrue(text.contains(TaskRepository.ACTIVE_DEPARTMENT),
                    "任务历史普通读取也排除归档：" + text);
            assertFalse(containsTaskDisabled(text),
                    "任务历史普通读取不得恢复删除标记：" + text);
        }
    }

    @Test
    @DisplayName("已完成任务的负责人与内容没有普通写入器")
    void completedTaskOwnershipAndContentHaveNoOrdinaryWriter() throws Exception {
        Set<String> setters = Arrays.stream(Task.class.getDeclaredMethods())
                .map(Method::getName)
                .collect(java.util.stream.Collectors.toSet());
        for (String forbidden : List.of("setDepartmentId", "setResponsibleUserId", "setCreatorId",
                "setStatus", "setCompletedTime", "setCreatedTime", "setDisabled")) {
            assertFalse(setters.contains(forbidden),
                    "Task 不得提供普通归属/生命周期写入器：" + forbidden);
        }

        Method edit = Task.class.getMethod("edit", String.class, String.class,
                Instant.class, Instant.class, boolean.class);
        for (Class<?> parameter : edit.getParameterTypes()) {
            assertFalse(parameter == Long.class || parameter == Integer.class,
                    "内容编辑入口不得接受部门/负责人等归属标识：" + parameter);
        }

        Method succession = TaskRepository.class.getMethod("updateResponsibleIfCurrent",
                Long.class, Long.class, Long.class);
        Query query = succession.getAnnotation(Query.class);
        assertNotNull(query, "负责人写入必须是条件 JPQL");
        assertTrue(query.value().contains("t.responsibleUserId = :expected"),
                "负责人只在期望值仍匹配时由系统改写：" + query.value());
        assertTrue(query.value().contains("t.status <> com.pandora.server.schema.TaskStatus.CLOSED"),
                "已完成任务跳过负责人顺延：" + query.value());
        assertTrue(query.value().contains(TaskRepository.ACTIVE_DEPARTMENT),
                "归档任务跳过普通顺延：" + query.value());
    }

    @Test
    @DisplayName("数据访问层不提供任务物理删除能力")
    void repositoryExposesNoPhysicalDelete() {
        List<String> exposed = Arrays.stream(TaskRepository.class.getMethods())
                .map(Method::getName)
                .toList();

        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("delete")),
                "任务实体只做逻辑完成，仓储不得暴露 delete：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("remove")),
                "同上，remove 也算物理删除：" + exposed);
        assertTrue(exposed.stream().noneMatch(name -> name.startsWith("purge")),
                "同上，purge 也算物理删除：" + exposed);
    }

    private static void assertParamNames(Method method, String... names) {
        Set<String> actual = Arrays.stream(method.getParameters())
                .map(parameter -> parameter.getAnnotation(Param.class))
                .filter(annotation -> annotation != null)
                .map(Param::value)
                .collect(java.util.stream.Collectors.toSet());
        for (String name : names) {
            assertTrue(actual.contains(name),
                    method.getName() + " 缺少目标 scope 参数 @" + name + "：" + actual);
        }
    }

    private static boolean containsTaskDisabled(String text) {
        return Pattern.compile("(?<![A-Za-z0-9_])t\\.disabled\\b").matcher(text).find();
    }

    private static void assertArchiveGetterReturnsReadOnlyProjection(Method method) {
        String generic = method.getGenericReturnType().getTypeName();
        assertFalse(generic.equals("java.util.Optional<com.pandora.server.schema.Task>"),
                method.getName() + " 不得返回可写 Task 实体：" + generic);
        assertFalse(generic.equals("org.springframework.data.domain.Page<com.pandora.server.schema.Task>"),
                method.getName() + " 不得返回可写 Task 实体：" + generic);
        if (method.getName().equals("countArchived")) {
            assertEquals(long.class, method.getReturnType(), "归档计数只返回数量");
            return;
        }
        assertTrue(generic.contains("TaskArchiveSnapshot") || generic.contains("TaskListRow"),
                method.getName() + " 必须是归档/摘要只读投影：" + generic);
    }
}
