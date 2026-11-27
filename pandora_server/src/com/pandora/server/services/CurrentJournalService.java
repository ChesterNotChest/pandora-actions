package com.pandora.server.services;

import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.Journal;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.Optional;

/**
 * 读取某人某日当前已保存且未停用的日志原文。
 *
 * <p>只给报告模块的受限重试与 {@code canRetry} 资格判定使用；它不是通用
 * 日志读取入口，也不返回已停用日志。事务只包住这次读取，模型调用不在这里。
 */
@Service
public class CurrentJournalService {

    private final JournalRepository journals;

    public CurrentJournalService(JournalRepository journals) {
        this.journals = journals;
    }

    @Transactional(readOnly = true)
    public Optional<JournalView> current(long creatorId, LocalDate date) {
        return journals.daily(creatorId, date)
                .filter(journal -> !journal.isDisabled())
                .map(CurrentJournalService::view);
    }

    private static JournalView view(Journal journal) {
        return new JournalView(journal.getId(), journal.getContent(),
                journal.getCreatorId(), journal.getDate());
    }
}
