package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.User;
import com.pandora.server.services.TaskService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 任务 —— 增删改查、主页板块、视图、标记完成。
 *
 * <p>同一套接口同时服务员工端与管理端。规格对此有明确要求：由管理端创建的
 * 任务，其来源判定与员工端创建的完全一致 —— 由创建者与查看者的关系决定，
 * <b>不由「是在哪一端创建的」决定</b>。
 */
@RestController
@RequestMapping("/api/tasks")
public class TaskController {

    private final TaskService taskService;

    public TaskController(TaskService taskService) {
        this.taskService = taskService;
    }

    /** 当前用户可见的任务，按时间优先级排序。 */
    @GetMapping
    public ApiResponse<List<TaskDtos.TaskView>> list(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(taskService.listVisible(user));
    }

    /** 主页的四个板块。 */
    @GetMapping("/home")
    public ApiResponse<TaskDtos.HomePanels> home(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(taskService.homePanels(user));
    }

    /**
     * 视图（日历）某个月。
     *
     * <p>只有读取，没有写入 —— 排期只做呈现，对任务的改动发生在任务上。
     */
    @GetMapping("/calendar")
    public ApiResponse<TaskDtos.CalendarMonth> calendar(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @RequestParam int year,
            @RequestParam int month) {
        return ApiResponse.ok(taskService.calendar(user, year, month));
    }

    @GetMapping("/{id}")
    public ApiResponse<TaskDtos.TaskView> get(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        return ApiResponse.ok(taskService.get(user, id));
    }

    /** 某任务挂着的日志条，供主页与任务页的就地展开。 */
    @GetMapping("/{id}/entries")
    public ApiResponse<List<JournalDtos.JournalEntryView>> entries(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        return ApiResponse.ok(taskService.entriesOf(user, id));
    }

    @PostMapping
    public ApiResponse<TaskDtos.TaskView> create(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody TaskDtos.CreateTaskRequest req) {
        return ApiResponse.ok(taskService.create(user, req));
    }

    @PutMapping("/{id}")
    public ApiResponse<TaskDtos.TaskView> update(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @Valid @RequestBody TaskDtos.UpdateTaskRequest req) {
        return ApiResponse.ok(taskService.update(user, id, req));
    }

    @DeleteMapping("/{id}")
    public ApiResponse<Void> disable(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        taskService.disable(user, id);
        return ApiResponse.ok();
    }

    /** 标记完成。只有创建者能标记；完成即转为已关闭，并记下完成时间。 */
    @PostMapping("/{id}/finish")
    public ApiResponse<TaskDtos.TaskView> finish(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        return ApiResponse.ok(taskService.finish(user, id));
    }

    /** 重新打开。同样限创建者。 */
    @PostMapping("/{id}/reopen")
    public ApiResponse<TaskDtos.TaskView> reopen(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        return ApiResponse.ok(taskService.reopen(user, id));
    }
}
