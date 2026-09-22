package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.JobTitle;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.TaskPriority;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminStatsService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Arrays;
import java.util.List;

/**
 * 取值集合与管理端首页统计。
 *
 * <p>把取值集合做成接口而不是让客户端各写一份常量：职位名与职称都是规格定义的
 * 受限取值，客户端硬编码一份就意味着规格改字面量时要改两处。
 */
@RestController
@RequestMapping("/api/meta")
public class MetaController {

    private final AdminStatsService adminStatsService;

    public MetaController(AdminStatsService adminStatsService) {
        this.adminStatsService = adminStatsService;
    }

    /** 职位名：管理员、创始人、部门老总、团队长、员工。 */
    @GetMapping("/positions")
    public ApiResponse<List<Labeled>> positions(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(Arrays.stream(Position.values())
                .map(p -> new Labeled(p.label(), p.level()))
                .toList());
    }

    /**
     * 职称网格：4 序列 × 7 层级 = 28 个名称。
     *
     * <p>逐项给出序列与层级，使客户端能排布晋升通道，而不只是拿到一串名字。
     */
    @GetMapping("/job-titles")
    public ApiResponse<List<JobTitleItem>> jobTitles(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(JobTitle.grid().stream()
                .map(t -> new JobTitleItem(t.label(), t.track().label(), t.level()))
                .toList());
    }

    /** 任务优先级：高、低。 */
    @GetMapping("/task-priorities")
    public ApiResponse<List<String>> taskPriorities(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(Arrays.stream(TaskPriority.values()).map(TaskPriority::label).toList());
    }

    /** 任务状态：进行中、已关闭。不存在第三种取值。 */
    @GetMapping("/task-statuses")
    public ApiResponse<List<String>> taskStatuses(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(Arrays.stream(TaskStatus.values()).map(TaskStatus::label).toList());
    }

    /** 管理端首页的统计信息。 */
    @GetMapping("/admin-stats")
    public ApiResponse<TaskDtos.AdminStats> adminStats(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(adminStatsService.overview(user));
    }

    /** 一个取值与它的层级。 */
    public record Labeled(String label, int level) {
    }

    /** 一个职称及其在网格中的位置。 */
    public record JobTitleItem(String label, String track, int level) {
    }
}
