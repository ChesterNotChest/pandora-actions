package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

/**
 * 劳动合同的 HTTP 载荷。
 *
 * <p>列表/详情不含 OSS Key、上传凭据或签名信息；下载路径由服务端按合同 id
 * 生成，客户端不得自行拼 Key。日期一律 {@code yyyy-MM-dd}。
 */
public final class EmployeeContractDtos {

    private EmployeeContractDtos() {
    }

    @Schema(name = "EmployeeContractItem")
    public record Item(
            long contractId,
            long userId,
            String contractNo,
            String termType,
            LocalDate signedOn,
            LocalDate startsOn,
            LocalDate endsOn,
            String salary,
            @Schema(description = "DISABLED / PENDING / ACTIVE / EXPIRED") String status,
            @Schema(description = "仅在生效中且 0–30 天内非空") Integer daysRemaining,
            String attachmentName,
            String downloadPath,
            Instant disabledAt) {
    }

    @Schema(name = "EmployeeContractPage")
    public record Page(
            List<Item> items,
            int page,
            int size,
            long total,
            @Schema(description = "全局默认合同；不受当前页限制") Long defaultContractId,
            LocalDate asOfDate) {
    }

    @Schema(name = "EmployeeContractCreateRequest")
    public record CreateRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 64) String contractNo,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "FIXED 或 INDEFINITE") String termType,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED) LocalDate signedOn,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED) LocalDate startsOn,
            @Schema(description = "INDEFINITE 必须为空；FIXED 必须不早于 startsOn") LocalDate endsOn,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "人民币月薪，最多 16 位整数与 2 位小数且大于 0") String salary,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "本员工本次上传返回的签名凭据") String uploadReceipt) {
    }

    @Schema(name = "EmployeeContractRecognition")
    public record Recognition(
            String idCard,
            String name,
            String phone,
            LocalDate startsOn,
            LocalDate endsOn,
            String salary) {
    }

    @Schema(name = "EmployeeContractRecognitionRequest")
    public record RecognitionRequest(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED,
                    description = "本员工本次上传返回的签名凭据") String uploadReceipt) {
    }

    @Schema(name = "EmployeeContractUpload")
    public record UploadReceipt(
            String uploadReceipt,
            String fileName,
            long size,
            Instant expiresAt) {
    }

    @Schema(name = "EmployeeContractDisableResult")
    public record DisableResult(long contractId, Instant disabledAt) {
    }

    @Schema(name = "EmployeeContractReminderQuery")
    public record ReminderQuery(
            @Schema(description = "本页至多 100 个正整数用户 id；重复值去重") List<Long> userIds) {
    }

    @Schema(name = "EmployeeContractReminderItem")
    public record ReminderItem(long userId, com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind kind, Long contractId, Integer daysRemaining) {
    }

    @Schema(name = "EmployeeContractReminderResponse")
    public record ReminderResponse(LocalDate asOfDate, List<ReminderItem> items) {
    }
}
