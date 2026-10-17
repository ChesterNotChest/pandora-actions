package com.pandora.server.adapters;
import com.pandora.server.ports.UserNamesPort;
import com.pandora.server.services.BusinessException;
import org.springframework.stereotype.Component;
import java.util.Collection;
import java.util.Map;
@Component
public class UnavailableUserNames implements UserNamesPort {
    public Map<Long, String> realNamesOf(Collection<Long> userIds) {
        throw new BusinessException("INTERNAL_ERROR", 500, "用户姓名接口尚未接入");
    }
}
