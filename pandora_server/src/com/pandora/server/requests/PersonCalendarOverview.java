package com.pandora.server.requests;

/**
 * 目标员工月概览。
 *
 * <p>只返回目标页允许展示的最小资料字段与任务计数：姓名、电话、邮箱、月份、已完成、
 * 可执行（进行中+已完成）、是否适用。不返回身份证号、生日、MBTI、百分比或其他
 * 人员资料；完成率的整数显示规则由客户端共享函数按这两个计数计算。
 */
public record PersonCalendarOverview(
        long userId,
        String name,
        String phone,
        String email,
        String month,
        long completed,
        long executable,
        boolean applicable
) {
}
