package com.pandora.server.requests;

import com.pandora.server.schema.User;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.AccountStatus;

/** 集合查询专用投影；不加载摘要之外的实体列。 */
public record UserListRow(
        Long id,
        String username,
        String realName,
        Position position,
        String phone,
        String mbti,
        AccountStatus status,
        String avatarObjectKey,
        Integer departmentId,
        Integer teamId
) {
    public UserListRow(Long id,String username,String realName,Position position,String phone,String mbti,AccountStatus status,String avatarObjectKey) {this(id,username,realName,position,phone,mbti,status,avatarObjectKey,null,null);}
    public static UserListRow of(User value) {
        return new UserListRow(
                value.getId(),
                value.getUsername(),
                value.getRealName(),
                value.getPosition(),
                value.getPhone(),
                value.getMbti(),
                value.getStatus(),
                value.getAvatarObjectKey(), value.isActive()?value.getDepartmentId():null, value.isActive()?value.getTeamId():null);
    }
}
