package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.User;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.ViewAssembler;
import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;

/**
 * 个人日志。
 *
 * <p>日志入口有两个面：<b>日志页</b>与<b>任务页</b>，由右下角的翻转控件切换。
 * 这两个面各自的数据都由本控制器给出 —— 日志页取日志与日志条，任务页取任务。
 * 「哪一面」是客户端的呈现状态，服务端不必知道。
 */
@RestController
@RequestMapping("/api/journals")
public class JournalController {

    private final JournalService journalService;
    private final TaskService taskService;
    private final ViewAssembler assembler;

    public JournalController(JournalService journalService,
                             TaskService taskService,
                             ViewAssembler assembler) {
        this.journalService = journalService;
        this.taskService = taskService;
        this.assembler = assembler;
    }

    /**
     * 取某一天的个人日志。
     *
     * <p>没有时返回 {@code data: null} 而不是伪造一条空的 —— 每人每天至多一条，
     * 「今天还没写」是一个合法状态。
     */
    @GetMapping
    public ApiResponse<JournalDtos.JournalView> byDate(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @RequestParam(required = false) Long userId,
            @RequestParam(required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        LocalDate target = date == null ? LocalDate.now() : date;
        return ApiResponse.ok(journalService.byDate(user, userId, target).orElse(null));
    }

    /** 历史日志，按日期倒序。 */
    @GetMapping("/history")
    public ApiResponse<List<JournalDtos.JournalSummary>> history(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @RequestParam(required = false) Long userId) {
        return ApiResponse.ok(journalService.history(user, userId));
    }

    /**
     * 任务页：与当前用户相关的任务，公司任务与个人任务都出现。
     *
     * <p>来源是算出来的，故这里不需要按来源过滤 —— 两类都会在结果里。
     */
    @GetMapping("/tasks")
    public ApiResponse<List<TaskDtos.TaskView>> tasks(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(taskService.listVisible(user));
    }

    /**
     * 保存日志 —— 新建与编辑共用。
     *
     * <p>保存后服务端<b>自动</b>走完「拆解日志条 → 分析」整条链路。故这个接口
     * 会等到模型返回才响应，耗时以秒计。链路失败即整个保存失败并返回错误 ——
     * 不降级、不旁路。
     */
    @PostMapping
    public ApiResponse<JournalDtos.JournalView> save(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody JournalDtos.SaveJournalRequest req) {
        return ApiResponse.ok(journalService.save(user, req));
    }
}
