package com.pandora.server.tests.UserTest;

import com.aliyun.oss.OSS;
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorageProperties;
import com.pandora.server.services.shared.oss.OssStorage.Entry;
import com.pandora.server.services.shared.oss.OssStorage.Page;
import com.pandora.server.services.shared.oss.OssStorage.StoredObject;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;

/** 头像 Service 的本地对象替身；真实 OSS 行为由 OssStorageTest/LiveTest 覆盖。 */
class TestOssStorage extends OssStorage {

    private final Path root;
    private final java.util.Map<String, Instant> timestamps = new java.util.HashMap<>();
    int putCount;
    int deleteCount;
    boolean failDelete;
    boolean failPut;
    boolean failGet;
    OssStorageException.Reason getFailureReason;
    byte[] lastPut;
    String lastPutKey;
    String lastPutContentType;
    int getCount;
    final List<String> getKeys = new java.util.ArrayList<>();
    final List<String> putKeys = new java.util.ArrayList<>();
    final List<String> deleteKeys = new java.util.ArrayList<>();
    boolean losePutResponse;
    boolean collideNext;
    boolean failListOnce;
    java.util.concurrent.CountDownLatch blockPut;
    java.util.concurrent.CountDownLatch putStarted;

    TestOssStorage(Path root) {
        super(properties(), (OSS) null);
        this.root = root;
    }

    @Override
    public void put(String key, byte[] content, long length, String contentType) {
        putCount++;
        putKeys.add(key);
        if (failPut) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "put", null, "forced put failure");
        }
        if (collideNext) {
            collideNext = false;
            throw new OssStorageException(
                    OssStorageException.Reason.CONFLICT, "put", null, "forced collision");
        }
        Path target = root.resolve(key);
        lastPut = content.clone();
        lastPutKey = key;
        lastPutContentType = contentType;
        try {
            java.util.concurrent.CountDownLatch barrier = blockPut;
            if (barrier != null) {
                if (putStarted != null) putStarted.countDown();
                barrier.await();
            }
            Files.createDirectories(target.getParent());
            if (Files.exists(target)) {
                throw new OssStorageException(
                        OssStorageException.Reason.CONFLICT, "put", null, "object exists");
            }
            Files.write(target, content);
            timestamps.put(key, Instant.now());
            if (losePutResponse) {
                losePutResponse = false;
                throw new OssStorageException(
                        OssStorageException.Reason.TIMEOUT_UNKNOWN, "put", null,
                        "forced lost response");
            }
        } catch (IOException ex) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "put", null, ex.getMessage());
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "put", null, "interrupted");
        }
    }

    @Override
    public StoredObject get(String key) {
        getCount++;
        getKeys.add(key);
        if (getFailureReason != null) {
            throw new OssStorageException(getFailureReason, "get", null, "forced get failure");
        }
        if (failGet) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "get", null, "forced get failure");
        }
        Path target = root.resolve(key);
        try {
            if (!Files.isRegularFile(target)) {
                throw new OssStorageException(
                        OssStorageException.Reason.NOT_FOUND, "get", null, "missing");
            }
            byte[] bytes = Files.readAllBytes(target);
            ByteArrayInputStream input = new ByteArrayInputStream(bytes);
            return new StoredObject(input, bytes.length, "image/png", null, input);
        } catch (IOException ex) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "get", null, ex.getMessage());
        }
    }

    @Override
    public void delete(String key) {
        deleteCount++;
        deleteKeys.add(key);
        if (failDelete) {
            throw new IllegalStateException("forced delete runtime failure");
        }
        try {
            Files.deleteIfExists(root.resolve(key));
        } catch (IOException ex) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "delete", null, ex.getMessage());
        }
    }

    @Override
    public Page list(String prefix, String cursor, int limit) {
        if (failListOnce) {
            failListOnce = false;
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "list", null, "forced list failure");
        }
        try (var paths = Files.walk(root)) {
            List<Entry> entries = new ArrayList<>();
            for (Path path : paths.filter(Files::isRegularFile).toList()) {
                String key = root.relativize(path).toString().replace('\\', '/');
                if (key.startsWith(prefix)) {
                    entries.add(new Entry(key, timestamps.getOrDefault(key, Instant.now())));
                }
            }
            entries.sort(Comparator.comparing(Entry::key));
            if (cursor != null) {
                entries.removeIf(entry -> entry.key().compareTo(cursor) <= 0);
            }
            boolean more = entries.size() > limit;
            List<Entry> page = more ? entries.subList(0, limit) : entries;
            return new Page(page, more ? page.get(page.size() - 1).key() : null);
        } catch (IOException ex) {
            throw new OssStorageException(
                    OssStorageException.Reason.UNAVAILABLE, "list", null, ex.getMessage());
        }
    }

    void write(long userId, String objectKey, byte[] bytes) {
        if (!AvatarObjectKeys.isOwnedBy(userId, objectKey)) {
            throw new IllegalArgumentException("foreign key");
        }
        put(objectKey, bytes, bytes.length, "image/png");
    }

    Optional<byte[]> read(long userId, String objectKey) {
        if (!AvatarObjectKeys.isOwnedBy(userId, objectKey)) {
            return Optional.empty();
        }
        try {
            Path target = root.resolve(objectKey);
            return Files.isRegularFile(target)
                    ? Optional.of(Files.readAllBytes(target)) : Optional.empty();
        } catch (IOException ex) {
            return Optional.empty();
        }
    }

    boolean exists(long userId, String objectKey) {
        return read(userId, objectKey).isPresent();
    }

    boolean rawExists(String objectKey) {
        return Files.isRegularFile(root.resolve(objectKey));
    }

    Path root() {
        return root;
    }

    List<String> keys(long userId) {
        try (var paths = Files.walk(root)) {
            return paths.filter(Files::isRegularFile)
                    .map(path -> root.relativize(path).toString().replace('\\', '/'))
                    .filter(key -> AvatarObjectKeys.isOwnedBy(userId, key))
                    .toList();
        } catch (IOException ex) {
            return List.of();
        }
    }

    void setTimestamp(String key, Instant timestamp) {
        timestamps.put(key, timestamp);
    }

    void reset() {
        putCount = 0;
        deleteCount = 0;
        failDelete = false;
        failPut = false;
        failGet = false;
        getFailureReason = null;
        lastPut = null;
        lastPutKey = null;
        lastPutContentType = null;
        getCount = 0;
        getKeys.clear();
        putKeys.clear();
        deleteKeys.clear();
        losePutResponse = false;
        collideNext = false;
        failListOnce = false;
        blockPut = null;
        putStarted = null;
        timestamps.clear();
        try (var paths = Files.walk(root)) {
            paths.sorted(Comparator.reverseOrder()).forEach(path -> {
                try {
                    Files.deleteIfExists(path);
                } catch (IOException ignored) {
                }
            });
        } catch (IOException ignored) {
        }
    }

    private static OssStorageProperties properties() {
        OssStorageProperties properties = new OssStorageProperties();
        properties.setBucket("test-bucket");
        properties.setRegion("cn-hangzhou");
        properties.setKeyPrefix("dev");
        properties.setCredentialsMode(OssStorageProperties.CREDENTIALS_MODE_ECS_RAM_ROLE);
        properties.validate();
        return properties;
    }
}
