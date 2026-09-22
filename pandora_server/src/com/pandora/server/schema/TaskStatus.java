package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 任务状态。取值集合照抄 {@code task-management}：「进行中」「已关闭」。
 *
 * <p><b>不存在第三种取值。</b>任务没有独立于「已关闭」的完成态 ——
 * 「标记完成」是一个动作，它把状态转为已关闭，而不是一个并列的状态。
 */
public enum TaskStatus {

    IN_PROGRESS("进行中"),
    CLOSED("已关闭");

    private final String label;

    TaskStatus(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }

    /** 标记完成即转为已关闭。 */
    public static TaskStatus afterFinish() {
        return CLOSED;
    }

    public static TaskStatus of(String label) {
        for (TaskStatus s : values()) {
            if (s.label.equals(label)) {
                return s;
            }
        }
        throw new IllegalArgumentException("未知任务状态: " + label);
    }

    @Converter(autoApply = true)
    public static class Mapper implements AttributeConverter<TaskStatus, String> {

        @Override
        public String convertToDatabaseColumn(TaskStatus attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public TaskStatus convertToEntityAttribute(String dbData) {
            return dbData == null ? null : TaskStatus.of(dbData);
        }
    }
}
