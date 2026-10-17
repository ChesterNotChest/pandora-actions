package com.pandora.server.adapters;
import com.pandora.server.ports.TeamMembershipPort;
import com.pandora.server.services.BusinessException;
import org.springframework.stereotype.Component;
@Component
public class UnavailableTeamMembership implements TeamMembershipPort {
    public boolean memberOfDepartmentTeam(Long userId, Integer deptId) {
        throw new BusinessException("INTERNAL_ERROR", 500, "团队成员事实接口尚未接入");
    }
}
