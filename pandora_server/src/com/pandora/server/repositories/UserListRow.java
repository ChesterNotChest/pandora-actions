package com.pandora.server.repositories;

import com.pandora.server.schema.User;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.AccountStatus;

/** 集合查询专用投影；不加载摘要之外的实体列。 */
public record UserListRow(
        Long id,
        String username,
        String realName,
        Integer age,
        Position position,
        String phone,
        String mbti,
        AccountStatus status
) {
    public static UserListRow of(User value) {
        return new UserListRow(
                value.getId(),
                value.getUsername(),
                value.getRealName(),
                value.getAge(),
                value.getPosition(),
                value.getPhone(),
                value.getMbti(),
                value.getStatus());
    }
}
