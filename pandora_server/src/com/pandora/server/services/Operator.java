package com.pandora.server.services;

import com.pandora.server.schema.PositionName;

/**
 * 当前操作者：身份与职位。
 *
 * <p>权限判定需要两件事 —— 你是谁、你是什么职位。把两者装在一起，
 * 是因为它们在判定中从不单独出现：只给职位会失去「自己」的判据，
 * 只给身份会失去上下级比较的依据。
 *
 * @param userId       用户标识
 * @param positionName 职位名
 */
public record Operator(Integer userId, PositionName positionName) {
}
