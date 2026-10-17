package com.pandora.server.requests;

/**
 * 计数结果。
 *
 * <p>管理端首页的指标由各来源表各自计数（{@code frontend--admin-home}），
 * 故每个来源表提供一个独立的计数形状，而不是把所有指标塞进一个聚合响应 ——
 * 单项来源失败时其余指标仍可照常展示。
 *
 * @param count 真实计数；零就是零，不用占位值或估算
 */
public record CountResult(long count) {
}
