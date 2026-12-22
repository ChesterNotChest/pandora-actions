package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

import java.io.ByteArrayInputStream;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 劳动合同测试的受控对象存储替身。
 *
 * <p>只存在于测试装配，不是生产回退；读写真实字节并保留 Key/时间，供 HTTP
 * 上传、受控下载和清理引用验证使用。
 */
public final class EmployeeContractTestOss {

    private EmployeeContractTestOss() {
    }

    @TestConfiguration(proxyBeanMethods = false)
    public static class Configuration {

        @Bean
        @Primary
        public OssStorageProperties employeeContractTestOssProperties() {
            OssStorageProperties properties = new OssStorageProperties();
            properties.setBucket("pandora-test-contract");
            properties.setRegion("cn-hangzhou");
            properties.setKeyPrefix("contract-test");
            properties.setCredentialsMode(OssStorageProperties.CREDENTIALS_MODE_ECS_RAM_ROLE);
            properties.validate();
            return properties;
        }

        @Bean
        @Primary
        public MemoryOssStorage employeeContractTestOssStorage(OssStorageProperties properties) {
            return new MemoryOssStorage(properties);
        }
    }

    /** 字节级内存对象存储；测试结束后随上下文释放。 */
    public static final class MemoryOssStorage extends OssStorage {

        private final Map<String, Stored> objects = new ConcurrentHashMap<>();

        public MemoryOssStorage(OssStorageProperties properties) {
            super(properties, (com.aliyun.oss.OSS) null);
        }

        @Override
        public void put(String key, byte[] content, long length, String contentType) {
            if (content == null || length != content.length) {
                throw new IllegalArgumentException("invalid content length");
            }
            objects.put(key, new Stored(content.clone(), Instant.now(), contentType));
        }

        @Override
        public StoredObject get(String key) {
            Stored stored = objects.get(key);
            if (stored == null) {
                throw new OssStorageException(OssStorageException.Reason.NOT_FOUND,
                        "get", null, "object not found");
            }
            ByteArrayInputStream input = new ByteArrayInputStream(stored.bytes());
            return new StoredObject(input, stored.bytes().length, stored.contentType(), null, input);
        }

        @Override
        public byte[] read(String key, Instant deadline) {
            Stored stored = objects.get(key);
            if (stored == null) {
                throw new OssStorageException(OssStorageException.Reason.NOT_FOUND,
                        "read", null, "object not found");
            }
            if (deadline == null || !Instant.now().isBefore(deadline)) {
                throw new OssStorageException(OssStorageException.Reason.TIMEOUT_UNKNOWN,
                        "read", null, "request budget exhausted before the attempt started");
            }
            return stored.bytes().clone();
        }

        @Override
        public void delete(String key) {
            objects.remove(key);
        }

        @Override
        public Page list(String prefix, String cursor, int limit) {
            List<Entry> entries = new ArrayList<>();
            for (Map.Entry<String, Stored> entry : objects.entrySet()) {
                if (entry.getKey().startsWith(prefix)) {
                    entries.add(new Entry(entry.getKey(), entry.getValue().lastModified()));
                }
            }
            entries.sort(Comparator.comparing(Entry::key));
            if (cursor != null) {
                entries.removeIf(entry -> entry.key().compareTo(cursor) <= 0);
            }
            boolean more = entries.size() > limit;
            List<Entry> page = more ? entries.subList(0, limit) : entries;
            return new Page(page, more ? page.get(page.size() - 1).key() : null);
        }

        @Override
        public void close() {
            objects.clear();
        }

        public boolean exists(String key) {
            return objects.containsKey(key);
        }

        public byte[] bytes(String key) {
            Stored stored = objects.get(key);
            return stored == null ? null : stored.bytes().clone();
        }

        public void setLastModified(String key, Instant instant) {
            Stored stored = objects.get(key);
            if (stored != null) {
                objects.put(key, new Stored(stored.bytes(), instant, stored.contentType()));
            }
        }

        public String newOrphanKey(long userId) {
            return "contract-test/employee-contracts/" + userId + "/" + UUID.randomUUID() + ".pdf";
        }

        public int size() {
            return objects.size();
        }

        private record Stored(byte[] bytes, Instant lastModified, String contentType) {
        }
    }
}
