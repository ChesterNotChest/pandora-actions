package com.pandora.server.services;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractRecognition;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserModule.EmployeeOnboardingPort;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.UserModule.UserOperations;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.oss.OssStorage;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Map;

/**
 * 劳动合同的公开事务入口与管理员资格。
 *
 * <p>所有读写都要求 {@code mng:view/edit:ectr}；其他职位（含创始人）均为 stp。
 * 创建/停用持目标用户行锁后写事实，读取与提醒不写业务审计。
 */
@Service
public class EmployeeContractService implements EmployeeOnboardingPort {

    /** 受控下载：文件名与可关闭对象一起返回，由控制器写出后关闭。 */
    public record DownloadFile(String fileName, OssStorage.StoredObject object) {
    }

    private final EmployeeContractOperations operations;
    private final EmployeeContractAttachments attachments;
    private final PermissionService permissions;
    private final AdminAuditRecorder audit;
    private final Clock clock;
    private final EmployeeContractRecognition recognition;
    private final UserLifecycleLockPort userLocks;
    private final UserOperations userOperations;
    private final TransactionTemplate onboardingTx;
    private final long aiReadTimeoutSeconds;

    /** 兼容既有识别单测的轻量构造；首合同原子入口需使用完整 Spring 构造。 */
    public EmployeeContractService(EmployeeContractOperations operations,
                                   EmployeeContractAttachments attachments,
                                   EmployeeContractRecognition recognition,
                                   PermissionService permissions,
                                   AdminAuditRecorder audit,
                                   Clock clock,
                                   long aiReadTimeoutSeconds) {
        this.operations = operations;
        this.attachments = attachments;
        this.permissions = permissions;
        this.audit = audit;
        this.clock = clock;
        this.recognition = recognition;
        this.userLocks = null;
        this.userOperations = null;
        this.onboardingTx = null;
        this.aiReadTimeoutSeconds = aiReadTimeoutSeconds;
    }

    @Autowired
    public EmployeeContractService(EmployeeContractOperations operations,
                                   EmployeeContractAttachments attachments,
                                   PermissionService permissions,
                                   AdminAuditRecorder audit,
                                   Clock clock,
                                   EmployeeContractRecognition recognition,
                                   UserLifecycleLockPort userLocks,
                                   UserOperations userOperations,
                                   PlatformTransactionManager transactionManager,
                                   @Value("${pandora.ai.read-timeout-seconds:180}")
                                   long aiReadTimeoutSeconds) {
        this.operations = operations;
        this.attachments = attachments;
        this.permissions = permissions;
        this.audit = audit;
        this.clock = clock;
        this.recognition = recognition;
        this.userLocks = userLocks;
        this.userOperations = userOperations;
        this.aiReadTimeoutSeconds = aiReadTimeoutSeconds;
        this.onboardingTx = new TransactionTemplate(transactionManager);
        this.onboardingTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRED);
        this.onboardingTx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
    }

    @Transactional(readOnly = true)
    public EmployeeContractDtos.Page page(UserFact actor, long userId, int page, int size) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        return operations.page(userId, page, size);
    }

    @Transactional(readOnly = true)
    public EmployeeContractDtos.Item detail(UserFact actor, long userId, long contractId) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        return operations.detail(userId, contractId);
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public EmployeeContractDtos.Item create(UserFact actor, long userId,
                                            EmployeeContractDtos.CreateRequest request) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        EmployeeContract contract = operations.create(actor, userId, request);
        return operations.detail(userId, contract.getId());
    }

    /** 已有员工合同识别：不占事务，统一截止时间覆盖对象读取、页图渲染和模型调用。 */
    public EmployeeContractDtos.Recognition recognize(UserFact actor, long userId,
                                                      String uploadReceipt) {
        Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180L));
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        operations.requireTargetUser(userId);
        EmployeeContractAttachments.Uploaded uploaded =
                attachments.verify(uploadReceipt, actor.id(), userId);
        byte[] bytes = attachments.readVerified(uploaded, deadline);
        return recognition.recognize(bytes, deadline);
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public EmployeeContractDtos.DisableResult disable(UserFact actor, long userId,
                                                      long contractId) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        EmployeeContract contract = operations.disable(actor, userId, contractId);
        return new EmployeeContractDtos.DisableResult(contract.getId(), contract.getDisabledAt());
    }

    /** 待入职附件没有目标用户，上传阶段不创建用户或用户审计。 */
    public EmployeeContractDtos.UploadReceipt uploadForNewEmployee(UserFact actor, MultipartFile file) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        var receipt = attachments.uploadPending(actor.id(), file);
        return new EmployeeContractDtos.UploadReceipt(receipt.token(), file.getOriginalFilename(),
                receipt.size(), receipt.expiresAt());
    }

    /** 待入职识别：不占用数据库事务，统一绝对截止时间覆盖 OSS 读取、页图渲染与模型调用。 */
    public EmployeeContractDtos.Recognition recognizeForNewEmployee(UserFact actor,
                                                                    String uploadReceipt) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180L));
        EmployeeContractAttachments.Uploaded uploaded =
                attachments.verifyPending(uploadReceipt, actor.id());
        byte[] bytes = attachments.readVerified(uploaded, deadline);
        return recognition.recognize(bytes, deadline);
    }

    /**
     * 管理员新增员工与首份合同原子创建：先锁上传管理员行，再失效授权修订并复核对象，
     * 同一事务写入人员、合同与两条审计；任一步失败整体回滚。
     */
    @Override
    public UserDtos.InitialPasswordDelivered createEmployeeWithFirstContract(
            UserFact actor, UserDtos.CreateRequest request, Runnable authorizationInvalidator) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        if (request == null) {
            throw BusinessException.invalid("body", "请求体不能为空");
        }
        EmployeeContractDtos.CreateRequest contract = request.contract();
        if (contract == null) {
            throw BusinessException.invalid("contract", "首份劳动合同不能为空");
        }
        EmployeeContractOperations.validateCreateRequest(contract, "contract.");
        EmployeeContractAttachments.Uploaded uploaded;
        try {
            uploaded = attachments.verifyPending(contract.uploadReceipt(), actor.id());
        } catch (BusinessException ex) {
            throw withContractReceiptField(ex);
        }
        return onboardingTx.execute(status -> {
            userLocks.lock(actor.id());
            authorizationInvalidator.run();
            try {
                attachments.requireObjectMatches(uploaded);
            } catch (BusinessException ex) {
                throw withContractReceiptField(ex);
            }
            UserDtos.InitialPasswordDelivered delivered = userOperations.create(actor, request);
            operations.createForNewUser(actor, delivered.userId(), contract, uploaded);
            return delivered;
        });
    }

    private static BusinessException withContractReceiptField(BusinessException ex) {
        if (ex.fields().containsKey("uploadReceipt")) {
            return new BusinessException(ex.code(), ex.status(), ex.getMessage(),
                    Map.of("contract.uploadReceipt", ex.fields().get("uploadReceipt")));
        }
        return ex;
    }

    /**
     * 上传：先写 OSS 并签名凭据，再写成功审计；审计失败则整体失败，对象留给清理。
     */
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public EmployeeContractDtos.UploadReceipt upload(UserFact actor, long userId,
                                                     MultipartFile file) {
        permissions.require(actor, PermissionOperation.edit, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        operations.requireTargetUser(userId);
        EmployeeContractAttachments.Receipt receipt = attachments.upload(actor.id(), userId, file);
        audit.record(actor.id(), AuditAction.EMPLOYEE_CONTRACT_UPLOAD,
                com.pandora.server.schema.AuditTargetType.USER, userId, null, null,
                com.pandora.server.services.AdminAuditLogModule.AuditSnapshot.empty(),
                com.pandora.server.services.AdminAuditLogModule.AuditSnapshot.empty());
        return new EmployeeContractDtos.UploadReceipt(receipt.token(), file.getOriginalFilename(),
                receipt.size(), receipt.expiresAt());
    }

    @Transactional(readOnly = true)
    public DownloadFile openAttachment(UserFact actor, long userId, long contractId) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        EmployeeContract contract = operations.requireOwned(contractId, userId);
        String fileName = EmployeeContractStatus.safePdfFileName(contract.getContractNo());
        return new DownloadFile(fileName, attachments.open(contract.getAttachmentObjectKey()));
    }

    @Transactional(readOnly = true)
    public EmployeeContractDtos.ReminderResponse reminders(UserFact actor, List<Long> userIds) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.ectr,
                com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts.ownedBy(actor));
        return operations.reminders(userIds);
    }

    /** 清理服务复用：读合同实体，不暴露给 HTTP。 */
    @Transactional(readOnly = true)
    public EmployeeContract requireContract(long contractId, long userId) {
        return operations.requireOwned(contractId, userId);
    }
}
