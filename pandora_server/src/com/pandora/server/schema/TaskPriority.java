package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

/**
 * 任务优先级。取值集合照抄 {@code task-management}：「高」「低」。
 *
 * <p>这是任务上唯一一处「优先级」的含义 —— 组织架构没有这个概念
 * （原 Q-16 的前提不成立，已作废）。
 */
public enum TaskPriority {

    HIGH("高"),
    LOW("低");

    private final String label;

    TaskPriority(String label) {
        this.label = label;
    }

    public String label() {
        return label;
    }

    public static TaskPriority of(String label) {
        for (TaskPriority p : values()) {
            if (p.label.equals(label)) {
                return p;
            }
        }
        throw new IllegalArgumentException("未知优先级: " + label);
    }

    @Converter(autoApply = true)
    public static class Mapper implements AttributeConverter<TaskPriority, String> {

        @Override
        public String convertToDatabaseColumn(TaskPriority attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public TaskPriority convertToEntityAttribute(String dbData) {
            return dbData == null ? null : TaskPriority.of(dbData);
        }
    }
}
