package com.pandora.server.requests;

/**
 * 任务相对于某个用户的来源。
 *
 * <p>定义在通讯形状层而不是 {@code schema}：它<b>不是一个存储值</b>，而是由
 * 「创建者是谁」与「当前用户是谁」两个事实算出来的判定。同一条上级派发的任务，
 * 对下级是 {@link #COMPANY}、对上级本人是 {@link #PERSONAL} ——
 * 一列数据无法同时是这两个值，所以它根本没有对应的表结构。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「来源不是任务的存储列」。
 */
public enum TaskSource {

    /** 他人派发给当前用户的。 */
    COMPANY,

    /** 当前用户自己创建的。 */
    PERSONAL
}
