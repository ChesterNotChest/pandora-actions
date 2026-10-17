package com.pandora.server.services;

import com.pandora.server.repositories.AppUserRepository;
import com.pandora.server.schema.AppUser;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * {@link UserFacts} 的临时实现：只读 {@code app_user}。
 *
 * <p>只读是刻意的：组织三模块不修改用户记录，人员资料是与它们并列的另一个领域。
 */
@Component
public class UserFactsModule implements UserFacts {

    private final AppUserRepository appUserRepository;

    public UserFactsModule(AppUserRepository appUserRepository) {
        this.appUserRepository = appUserRepository;
    }

    @Override
    public boolean exists(Integer userId) {
        if (userId == null) {
            return false;
        }
        return appUserRepository.findByUserIdAndStatus(userId, RecordStatus.ENABLED).isPresent();
    }

    @Override
    public Optional<UserFact> findUserFact(Integer userId) {
        if (userId == null) {
            return Optional.empty();
        }
        return appUserRepository.findByUserIdAndStatus(userId, RecordStatus.ENABLED)
                .map(user -> new UserFact(user.getUserId(), user.getPositionName().toRole()));
    }

    @Override
    public Optional<String> realNameOf(Integer userId) {
        if (userId == null) {
            return Optional.empty();
        }
        return appUserRepository.findByUserIdAndStatus(userId, RecordStatus.ENABLED).map(AppUser::getRealName);
    }

    @Override
    public Map<Integer, String> realNamesOf(Collection<Integer> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return Map.of();
        }
        List<AppUser> users = appUserRepository.findByUserIdInAndStatus(userIds, RecordStatus.ENABLED);
        Map<Integer, String> names = new HashMap<>();
        for (AppUser user : users) {
            names.put(user.getUserId(), user.getRealName());
        }
        return names;
    }
}
