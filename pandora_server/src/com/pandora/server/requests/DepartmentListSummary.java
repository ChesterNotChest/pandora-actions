package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;

/**
 * 部门集合读取的摘要：识别、选择与当前操作者业务可见性提示。
 *
 * <p>只用于 {@code GET /api/departments} 的集合项；非集合归属摘要继续使用
 * {@link DepartmentSummary}，不携带也不读取该字段。
 *
 * @param deptId             部门标识
 * @param deptName           部门名
 * @param leaderId           负责人标识；尚未任命时为空
 * @param restrictedBusiness 该部门至少有一名目录可见成员超出当前操作者的人员级任务+日志查看；
 *                           纯提示，不参与任何授权判定
 */
public record DepartmentListSummary(Integer deptId, String deptName, Long leaderId,
                                    @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                                            description = "该部门存在超出当前操作者人员级任务+日志查看的可见成员") boolean restrictedBusiness) {
}
