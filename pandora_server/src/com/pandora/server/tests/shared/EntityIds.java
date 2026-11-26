package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import java.lang.reflect.Field;

/**
 * 测试辅助：给实体补上由数据库负责生成的字段（自增主键、审计时间）。
 *
 * <p>主键与时间戳都由数据库生成，实体因此只读。内存假仓储要冒充数据库，
 * 就必须自己发号、自己盖章 —— 这里用反射写回那些字段。
 *
 * <p>反射是这一处<b>有意</b>的代价：为测试在生产实体上开一个
 * {@code setId} 才是更坏的做法（那等于允许业务代码伪造主键）。
 * 另见 pom 中关于「测试类与被测类不同包，包级私有访问丢失」的说明。
 */
public final class EntityIds {

    private EntityIds() {
        // 工具类，不实例化。
    }

    /**
     * 把任意值写回实体的私有字段。
     *
     * @param entity    目标实体
     * @param fieldName 字段名
     * @param value     要写入的值
     */
    public static void assign(Object entity, String fieldName, Object value) {
        try {
            Field field = entity.getClass().getDeclaredField(fieldName);
            field.setAccessible(true);
            field.set(entity, value);
        } catch (ReflectiveOperationException ex) {
            throw new IllegalStateException("测试辅助无法写入字段：" + fieldName, ex);
        }
    }

    /**
     * 读实体的私有字段。
     *
     * @param entity    目标实体
     * @param fieldName 字段名
     */
    public static Object readValue(Object entity, String fieldName) {
        try {
            Field field = entity.getClass().getDeclaredField(fieldName);
            field.setAccessible(true);
            return field.get(entity);
        } catch (ReflectiveOperationException ex) {
            throw new IllegalStateException("测试辅助无法读取字段：" + fieldName, ex);
        }
    }

    /**
     * 读实体承载主键的私有字段。
     *
     * @param entity    目标实体
     * @param fieldName 字段名
     */
    public static Long read(Object entity, String fieldName) {
        return (Long) readValue(entity, fieldName);
    }
}
