package com.pandora.server.schema;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.util.List;

/**
 * 人员管理相关的数据形状。
 *
 * <p>人员管理以<b>列表</b>形式呈现，故列表项与详情分开：列表项只带呈现所需的
 * 字段，详情带全部。
 */
public final class UserDtos {

    private UserDtos() {
    }

    /**
     * 列表项。
     *
     * @param recordStatus 逻辑删除标记。人员「离职」同样落在 DISABLED 上，
     *                     故这一列兼作在职/离职的呈现依据
     */
    public record UserSummary(
            Long id,
            String username,
            String name,
            Integer age,
            String position,
            String jobTitle,
            String mbti,
            String avatarUrl,
            String recordStatus,
            List<NamedRef> departments,
            List<NamedRef> teams) {
    }

    /** 部门或团队的引用（id + 名称），供列表与树共用。 */
    public record NamedRef(Long id, String name) {
    }

    /** 新增人员。人员增删<b>仅限管理员</b>。 */
    public record CreateUserRequest(
            @NotBlank(message = "登录名不能为空") String username,
            @NotBlank(message = "口令不能为空") String password,
            @NotBlank(message = "姓名不能为空") String name,
            @Min(value = 0, message = "年龄不能为负") @Max(value = 200, message = "年龄超出范围") Integer age,
            @NotNull(message = "职位名不能为空") String position,
            String jobTitle,
            String mbti,
            String avatarUrl,
            List<Long> departmentIds,
            List<Long> teamIds) {
    }

    /**
     * 修改人员。字段为 {@code null} 表示不改动。
     *
     * <p>口令单列：{@code password} 为 {@code null} 或空串时不改口令，
     * 避免「编辑资料顺手清空了登录口令」这种事发生。
     */
    public record UpdateUserRequest(
            String password,
            String name,
            Integer age,
            String position,
            String jobTitle,
            String mbti,
            String avatarUrl,
            List<Long> departmentIds,
            List<Long> teamIds) {
    }

    /**
     * 「我的」页面的个人资料。本人可改的部分只有姓名、年龄、MBTI、头像 ——
     * <b>职位名与职称不在此列</b>：职位名由管理员在人员管理里改，
     * 职称按规格「只由管理员在管理端的人员管理页面逐人编辑」。
     */
    public record ProfileView(
            Long id,
            String username,
            String name,
            Integer age,
            String position,
            String jobTitle,
            String mbti,
            String avatarUrl,
            List<NamedRef> departments,
            List<NamedRef> teams) {
    }

    /** 本人修改个人资料。职位名与职称刻意不在可改字段内。 */
    public record UpdateProfileRequest(
            String name,
            Integer age,
            String mbti,
            String avatarUrl) {
    }

    /**
     * 「我的」页面的统计数据。
     *
     * <p>口径是<b>日志条</b>而不是任务完成率 —— 任务没有独立于「已关闭」的
     * 完成态，用完成率会失真。
     *
     * @param workTaskCount  工作量：挂有日志条的任务数量
     * @param entryCount     日志条总数
     * @param journalCount   日志条数
     * @param heatmap        贡献热力图的格子，每格一天
     */
    public record ProfileStats(
            long workTaskCount,
            long entryCount,
            long journalCount,
            List<HeatCell> heatmap) {
    }

    /**
     * 贡献热力图的一格。
     *
     * @param date  日期
     * @param count 当天的日志条数量，同时决定色的深浅
     */
    public record HeatCell(String date, long count) {
    }
}
