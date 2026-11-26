package com.pandora.server.services.UserModule;
import java.util.Collection;
import java.util.Map;
/** 用户模块提供有效用户姓名；未接入必须报错。 */
public interface UserNamesPort { Map<Long, String> realNamesOf(Collection<Long> userIds); }
