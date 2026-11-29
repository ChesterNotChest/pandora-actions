package com.pandora.server.tests.UserTest;

import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.oss.OssStorage;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

/** 单元事务同步模拟器；只验证同步语义，不是真实数据库事务证据。 */
final class TestAvatarTransactionSimulator extends AvatarService {

    private final TransactionTemplate transaction;

    TestAvatarTransactionSimulator(UserRepository users, PermissionService permissions,
                      UserLifecycleLockPort lifecycleLock, OssStorage storage,
                      String keyPrefix) {
        super(users, permissions, lifecycleLock, storage, keyPrefix,
                (userId, objectKey) -> storage.delete(objectKey));
        this.transaction = new TransactionTemplate(new TestTransactionManager());
    }

    @Override
    public UserDtos.AvatarUpload uploadOwn(
            com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact actor,
            MultipartFile file) {
        return transaction.execute(status -> super.uploadOwn(actor, file));
    }

    static final class TestTransactionManager implements PlatformTransactionManager {
        @Override
        public TransactionStatus getTransaction(TransactionDefinition definition) {
            TransactionSynchronizationManager.setActualTransactionActive(true);
            TransactionSynchronizationManager.initSynchronization();
            return new SimpleTransactionStatus();
        }

        @Override
        public void commit(TransactionStatus status) {
            List<TransactionSynchronization> synchronizations =
                    TransactionSynchronizationManager.getSynchronizations();
            synchronizations.forEach(TransactionSynchronization::afterCommit);
            synchronizations.forEach(s -> s.afterCompletion(TransactionSynchronization.STATUS_COMMITTED));
            TransactionSynchronizationManager.clearSynchronization();
            TransactionSynchronizationManager.setActualTransactionActive(false);
        }

        @Override
        public void rollback(TransactionStatus status) {
            List<TransactionSynchronization> synchronizations =
                    TransactionSynchronizationManager.getSynchronizations();
            synchronizations.forEach(s -> s.afterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK));
            TransactionSynchronizationManager.clearSynchronization();
            TransactionSynchronizationManager.setActualTransactionActive(false);
        }
    }
}
