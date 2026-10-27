package com.pandora.server.requests;

/**
 * 系统日志中的一条结构化详情。
 *
 * <p>键是动作白名单中的短字段名，值只允许短字符串、数字或布尔值，不嵌套对象、
 * 不保存请求载荷或字段前后差异。{@code truncated} 表示该条在写入时发生过截断，
 * 读取端因此能区分“值本来就这么短”和“服务端截短了”。
 *
 * @param key       详情键，长度有上限
 * @param value     安全值；只来自写入路径已经确定的事实
 * @param truncated 该条是否被截断
 */
public record AuditDetail(String key, Object value, boolean truncated) {
}
