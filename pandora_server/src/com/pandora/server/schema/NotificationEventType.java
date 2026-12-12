package com.pandora.server.schema;
public enum NotificationEventType {
    TASK_REVIEW_REQUESTED("任务发起审核请求"), TASK_CLOSE_REQUESTED("任务发起验收请求"),
    TASK_HANDOVER_REQUESTED("任务发起交接请求"),
    TASK_REVIEW_APPROVED("任务审核通过"), TASK_REVIEW_REJECTED("任务审核被驳回"),
    TASK_CLOSED("任务已完成"), TASK_CLOSE_REJECTED("验收申请被驳回"),
    TASK_COMMENT_CREATED("任务有新评论"), JOURNAL_COMMENT_CREATED("日志有新评论"),
    TASK_ASSIGNED("你被加入了任务"), TASK_CONTENT_UPDATED("任务内容已更新"),
    CUSTOMER_LIAISON_REQUESTED("客户对接审核请求"),
    CUSTOMER_LIAISON_APPROVED("客户对接审核通过"),
    CUSTOMER_LIAISON_REJECTED("客户对接审核被驳回");
    private final String title;
    NotificationEventType(String title) { this.title = title; }
    public String title() { return title; }
    public boolean request() { return this == TASK_REVIEW_REQUESTED || this == TASK_CLOSE_REQUESTED
            || this == TASK_HANDOVER_REQUESTED || this == CUSTOMER_LIAISON_REQUESTED; }
    /** 审核通过/关闭成功共用工作变动提示；其他事件沿用各自正文。 */
    public String resultBody(String taskName) {
        return switch (this) {
            case TASK_REVIEW_APPROVED -> taskName + "任务审核通过了，请留意工作变动。";
            case TASK_CLOSED -> taskName + "任务已完成，请留意工作动向。";
            default -> null;
        };
    }
}
