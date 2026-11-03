package com.pandora.server.schema;
public enum NotificationEventType {
    TASK_REVIEW_REQUESTED("任务发起审核请求"), TASK_CLOSE_REQUESTED("任务发起关闭请求"),
    TASK_REVIEW_APPROVED("任务审核通过"), TASK_REVIEW_REJECTED("任务审核被驳回"),
    TASK_CLOSED("任务成功关闭"), TASK_CLOSE_REJECTED("关闭申请被驳回"),
    TASK_COMMENT_CREATED("任务有新评论"), JOURNAL_COMMENT_CREATED("日志有新评论"),
    TASK_ASSIGNED("你被加入了任务"), TASK_CONTENT_UPDATED("任务内容已更新");
    private final String title;
    NotificationEventType(String title) { this.title = title; }
    public String title() { return title; }
    public boolean request() { return this == TASK_REVIEW_REQUESTED || this == TASK_CLOSE_REQUESTED; }
    /** 审核通过/关闭成功共用工作变动提示；其他事件沿用各自正文。 */
    public String resultBody(String taskName) {
        return switch (this) {
            case TASK_REVIEW_APPROVED -> taskName + "任务审核通过了，请留意工作变动。";
            case TASK_CLOSED -> taskName + "任务成功被关闭，请留意工作动向。";
            default -> null;
        };
    }
}
