package com.pandora.server.tests.shared;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

/** 集成测试共享的首份合同夹具：使用打桩附件事实，不访问真实 OSS。 */
public final class OnboardingContractTestSupport {

    private static final ObjectMapper JSON = JsonMapper.builder().findAndAddModules().build();

    private OnboardingContractTestSupport() {
    }

    public static void stubPending(EmployeeContractAttachments attachments) {
        when(attachments.verifyPending(anyString(), anyLong())).thenAnswer(invocation -> {
            long actorId = invocation.getArgument(1);
            String key = "employee-contracts/pending/" + actorId + "/" + UUID.randomUUID() + ".pdf";
            return new EmployeeContractAttachments.Uploaded(key, 10, "sha", Instant.now(),
                    Instant.now().plusSeconds(3600));
        });
    }

    public static EmployeeContractDtos.CreateRequest contract(String receipt, String contractNo) {
        try {
            return JSON.readValue("""
                    {
                      "contractNo": "%s",
                      "termType": "FIXED",
                      "signedOn": "2026-01-01",
                      "startsOn": "2026-01-01",
                      "endsOn": "2026-12-31",
                      "salary": "8000",
                      "uploadReceipt": "%s"
                    }
                    """.formatted(contractNo, receipt), EmployeeContractDtos.CreateRequest.class);
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    public static Map<String, Object> contractPayload() {
        Map<String, Object> contract = new LinkedHashMap<>();
        contract.put("contractNo", "HT-" + UUID.randomUUID().toString().substring(0, 8));
        contract.put("termType", "FIXED");
        contract.put("signedOn", "2026-01-01");
        contract.put("startsOn", "2026-01-01");
        contract.put("endsOn", "2026-12-31");
        contract.put("salary", "8000");
        contract.put("uploadReceipt", "receipt-" + UUID.randomUUID());
        return contract;
    }

    public static UserDtos.CreateRequest createUserRequest(String username, String realName,
                                                           String idCard, String email,
                                                           String phone, String mbti) {
        String receipt = "receipt-" + UUID.randomUUID();
        return new UserDtos.CreateRequest(username, realName, idCard, email, phone, mbti,
                contract(receipt, "HT-" + UUID.randomUUID().toString().substring(0, 8)));
    }
}
