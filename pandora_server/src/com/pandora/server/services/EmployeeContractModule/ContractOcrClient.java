package com.pandora.server.services.EmployeeContractModule;

import java.time.Instant;

/**
 * 合同 PDF 本地 OCR 的最小单端口。
 *
 * <p>实现必须遵守传入的统一绝对截止时间；失败统一抛出 AI_UPSTREAM_FAILED。
 */
public interface ContractOcrClient {

    String extractText(byte[] pdfBytes, Instant deadline);
}
