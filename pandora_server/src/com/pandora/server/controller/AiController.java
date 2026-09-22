package com.pandora.server.controller;

import com.pandora.server.schema.AiDtos;
import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.User;
import com.pandora.server.services.AiInsightService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * AI 分析页面。
 *
 * <p><b>没有「重新分析」以外的写接口</b>，也没有「模拟数据」一类的开关：
 * 日志变动之后的拆解与分析由 {@code JournalController} 自动触发，
 * 而这里只负责呈现与手动重算。
 */
@RestController
@RequestMapping("/api/ai")
public class AiController {

    private final AiInsightService aiInsightService;

    public AiController(AiInsightService aiInsightService) {
        this.aiInsightService = aiInsightService;
    }

    /**
     * 分析页面的呈现：客观数据 + 报告。
     *
     * <p><b>可以指定目标用户</b>：缺省是当前用户本人，给了 {@code userId} 就是
     * 那个人的分析页面。放行与否由权限矩阵的 {@code airp} 那一列判定 ——
     * 规格要求「一名用户查看另一名用户的分析结果」时依矩阵判定，而不是一律
     * 拒绝；判定落在服务端一处，客户端不做第二套口径。
     *
     * @param userId 目标用户 id，可缺省
     * @return 报告可能为空（当天还没有分析），此时 {@code reportUnavailableReason}
     *         给出说明。空的时候不编一份出来 —— 规格要求不降级、不构建旁路
     */
    @GetMapping("/insight")
    public ApiResponse<AiDtos.InsightView> insight(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @RequestParam(required = false) Long userId) {
        return ApiResponse.ok(aiInsightService.insightOf(user, userId));
    }

    /**
     * 重新开展一次分析。当天已有报告则<b>编辑那一份</b>，不新建第二份。
     *
     * <p>模型不可用时返回错误，不返回替代结果。
     *
     * <p><b>只有本人这一个目标</b>，没有目标用户参数：矩阵里 AI 报告的增改
     * 五行全是拦截，故「替别人触发一次分析」这条路径对任何职位都不该存在。
     * 本人这一次之所以成立，是因为它发生在自己那条链路上（写日志即自动开展），
     * 而不是对别人的报告做了一次放行的增改。
     */
    @PostMapping("/analyze")
    public ApiResponse<AiDtos.InsightView> analyze(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        aiInsightService.analyze(user);
        return ApiResponse.ok(aiInsightService.insightOf(user, null));
    }
}
