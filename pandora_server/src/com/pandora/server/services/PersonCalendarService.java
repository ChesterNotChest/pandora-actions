package com.pandora.server.services;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.PersonCalendarOverview;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.YearMonth;
import java.time.format.DateTimeParseException;
import java.util.Arrays;
import java.util.List;

/**
 * 目标员工月概览：最小资料 + 目标月任务计数。
 *
 * <p>人员级门禁只使用 {@link TaskPermission#canViewPersonCalendar(long, long)}；
 * 人员目录/资料可见性不替代该授权。目标不存在或停用返回 404，无权返回 403。
 *
 * <p>计数同时 AND 三件事：目标人员有效 {@code task_user} 关联、查看者原有任务范围、
 * 截止时间落在业务月半开区间。{@code completed} 只计已完成；{@code executable}
 * 计进行中+已完成；待审核/已驳回排除。不在服务端计算或舍入百分比。
 */
@Service
public class PersonCalendarService {

    private final UserRepository users;
    private final TaskRepository tasks;
    private final TaskPermission permission;
    private final BusinessTime time;

    public PersonCalendarService(UserRepository users,
                                 TaskRepository tasks,
                                 TaskPermission permission,
                                 BusinessTime time) {
        this.users = users;
        this.tasks = tasks;
        this.permission = permission;
        this.time = time;
    }

    /**
     * 读取目标员工月概览。
     *
     * @param actorId  查看者；由认证边界解析，不接受客户端自报
     * @param personId 目标人员
     * @param month    业务月 {@code YYYY-MM}；缺省为当前业务月
     */
    @Transactional(readOnly = true)
    public PersonCalendarOverview overview(long actorId, long personId, String month) {
        User target = users.findById(personId)
                .filter(user -> user.getStatus() == AccountStatus.ENABLED)
                .orElseThrow(ApiException::userNotFound);
        if (!permission.canViewPersonCalendar(actorId, personId)) {
            throw ApiException.forbidden();
        }
        YearMonth targetMonth = parseMonth(month);
        TaskPermission.TaskViewScope scope = permission.viewScope(actorId);
        if (!scope.allowed()) {
            return response(target, targetMonth, 0, 0);
        }
        TaskPermission.TargetAssociationScope targetScope =
                permission.targetAssociationScope(personId);
        List<Long> teamMemberIds = scope.teamMemberIds().isEmpty()
                ? List.of(-1L) : scope.teamMemberIds();
        Integer viewDepartmentId = scope.departmentId() == null ? -1 : scope.departmentId();
        Instant from = time.startOfMonth(targetMonth);
        Instant to = time.startOfNextMonth(targetMonth);
        long completed = tasks.countTargetTasksInWindow(
                List.of(TaskStatus.CLOSED), personId,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                from, to,
                scope.kind() == TaskPermission.TaskViewScope.Kind.ALL,
                scope.kind() == TaskPermission.TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskPermission.TaskViewScope.Kind.TEAM,
                scope.kind() == TaskPermission.TaskViewScope.Kind.OWNER,
                scope.kind() == TaskPermission.TaskViewScope.Kind.SELF_ANY,
                viewDepartmentId, teamMemberIds, actorId);
        long executable = tasks.countTargetTasksInWindow(
                enteredExecution(), personId,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                from, to,
                scope.kind() == TaskPermission.TaskViewScope.Kind.ALL,
                scope.kind() == TaskPermission.TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskPermission.TaskViewScope.Kind.TEAM,
                scope.kind() == TaskPermission.TaskViewScope.Kind.OWNER,
                scope.kind() == TaskPermission.TaskViewScope.Kind.SELF_ANY,
                viewDepartmentId, teamMemberIds, actorId);
        return response(target, targetMonth, completed, executable);
    }

    private static PersonCalendarOverview response(User target, YearMonth month,
                                                   long completed, long executable) {
        return new PersonCalendarOverview(
                target.getId(),
                target.getRealName(),
                target.getPhone(),
                target.getEmail(),
                month.toString(),
                completed,
                executable,
                executable > 0);
    }

    private YearMonth parseMonth(String month) {
        if (month == null || month.isBlank()) {
            return YearMonth.from(time.dateOf(time.now()));
        }
        try {
            return YearMonth.parse(month.trim());
        } catch (DateTimeParseException ex) {
            throw ApiException.validation("month", "月份格式应为 YYYY-MM");
        }
    }

    private static List<TaskStatus> enteredExecution() {
        return Arrays.stream(TaskStatus.values())
                .filter(TaskStatus::enteredExecution)
                .toList();
    }
}
