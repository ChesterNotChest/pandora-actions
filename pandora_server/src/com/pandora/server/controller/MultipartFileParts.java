package com.pandora.server.controller;

import com.pandora.server.services.shared.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.util.MultiValueMap;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.multipart.MultipartHttpServletRequest;

import java.util.List;

/**
 * 控制器层共享的 multipart 文件部分形状校验。
 *
 * <p>只检查容器已解析出的文件部分：要求文件部分总数恰好为 1、唯一字段名为
 * {@code file} 且文件对象非空。字段名缺失或错误由 Spring 参数绑定阶段处理
 * （{@code MissingServletRequestPartException} -> {@code handleMissingPart}），
 * 本辅助不重复该分支。调用方须在认证解析之后、进入业务服务之前调用它。
 *
 * <p>普通表单字段不参与计数，避免改变既有表单兼容策略。
 */
final class MultipartFileParts {

    static final String FILE_PART = "file";
    static final String SINGLE_FILE_MESSAGE = "仅支持上传单个 file 文件部分";

    private MultipartFileParts() {
    }

    /**
     * 拒绝重复同名 {@code file}、额外文件字段或多个文件部分的请求。
     *
     * <p>若请求不是 multipart（绑定阶段本应已失败），同样按形状错误拒绝。
     */
    static void requireSingleFilePart(HttpServletRequest request) {
        if (!(request instanceof MultipartHttpServletRequest multipart)) {
            throw ApiException.validation(FILE_PART, SINGLE_FILE_MESSAGE);
        }
        MultiValueMap<String, MultipartFile> fileMap = multipart.getMultiFileMap();
        int total = 0;
        for (List<MultipartFile> parts : fileMap.values()) {
            total += parts.size();
        }
        List<MultipartFile> fileParts = fileMap.get(FILE_PART);
        boolean valid = total == 1
                && fileMap.size() == 1
                && fileParts != null
                && fileParts.size() == 1
                && fileParts.get(0) != null;
        if (!valid) {
            throw ApiException.validation(FILE_PART, SINGLE_FILE_MESSAGE);
        }
    }
}
