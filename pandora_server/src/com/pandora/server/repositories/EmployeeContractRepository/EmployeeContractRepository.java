package com.pandora.server.repositories.EmployeeContractRepository;

import com.pandora.server.schema.EmployeeContract;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 劳动合同的只读与追加访问。
 *
 * <p>记录是签约事实，没有逻辑删除列也不提供物理删除；停用只写 disabled_at。
 * 重叠判定与批量提醒都在同一用户集合上查询，不按人循环。
 */
public interface EmployeeContractRepository extends Repository<EmployeeContract, Long> {

    EmployeeContract save(EmployeeContract contract);

    Optional<EmployeeContract> findById(Long id);

    /** 详情与下载都必须同时核验合同归属该员工。 */
    Optional<EmployeeContract> findByIdAndUserId(Long id, Long userId);

    /** 历史稳定顺序：startsOn DESC, contractId DESC。 */
    List<EmployeeContract> findByUserIdOrderByStartsOnDescIdDesc(Long userId);

    List<EmployeeContract> findByUserIdOrderByStartsOnDescIdDesc(Long userId, Pageable pageable);

    long countByUserId(Long userId);

    /** 同一员工当前未停用的全部合同，用于闭区间判定。 */
    List<EmployeeContract> findByUserIdAndDisabledAtIsNull(Long userId);

    /** 批量提醒：一次读取本页在职人员全部合同，含停用历史。 */
    List<EmployeeContract> findByUserIdIn(Collection<Long> userIds);

    List<EmployeeContract> findByEndsOnIn(Collection<LocalDate> endsOn);

    /** 上传对象是否已被任一合同引用，含已停用历史。 */
    boolean existsByAttachmentObjectKey(String attachmentObjectKey);

    List<EmployeeContract> findByAttachmentObjectKey(String attachmentObjectKey);

    /** 清理扫描按用户取引用，锁后复核。 */
    List<EmployeeContract> findByUserId(Long userId);
}
