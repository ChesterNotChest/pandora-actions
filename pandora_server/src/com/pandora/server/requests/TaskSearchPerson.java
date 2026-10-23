package com.pandora.server.requests;

/** 搜索内部最小人员投影；不作为接口响应或日志输出。 */
public record TaskSearchPerson(Long id, String realName, String username, String phone) { }
