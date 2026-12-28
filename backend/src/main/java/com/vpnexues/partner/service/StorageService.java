package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.config.AppProperties;
import org.springframework.stereotype.Service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.Map;

/**
 * Document storage. Uses the local filesystem by default so the stack runs with zero cloud
 * dependencies; the presigned-upload contract is identical to S3, so swapping in S3 later only
 * changes this class.
 */
@Service
public class StorageService {
    private final Path root;
    private final String publicBaseUrl;

    public StorageService(AppProperties props) {
        this.root = Path.of(props.uploadDir()).toAbsolutePath().normalize();
        this.publicBaseUrl = props.publicBaseUrl().replaceAll("/$", "");
        try {
            Files.createDirectories(root);
        } catch (IOException e) {
            throw new IllegalStateException("Cannot create upload directory " + root, e);
        }
    }

    public Map<String, Object> presignUpload(String key, String contentType) {
        String url = publicBaseUrl + "/v1/documents/upload?key=" + java.net.URLEncoder.encode(key, java.nio.charset.StandardCharsets.UTF_8);
        return Map.of(
                "url", url,
                "method", "PUT",
                "headers", Map.of("Content-Type", contentType),
                "key", key,
                "expiresIn", 300);
    }

    public void store(String partnerId, String key, byte[] bytes) {
        if (!key.matches("partners/" + java.util.regex.Pattern.quote(partnerId) + "/documents/[a-z_]+/(front|back|single)-[0-9a-f-]{36}\\.(jpg|png|pdf)")) {
            throw ApiException.badRequest("BAD_S3_KEY", "Upload the file with an upload URL first");
        }
        String signature = key.endsWith(".jpg") ? "ffd8ff" : key.endsWith(".png") ? "89504e470d0a1a0a" : "255044462d";
        if (bytes.length > 10 * 1024 * 1024 || !java.util.HexFormat.of().formatHex(bytes, 0, Math.min(8, bytes.length)).startsWith(signature))
            throw ApiException.badRequest("INVALID_UPLOAD", "Upload a supported file");
        Path target = resolve(key);
        try {
            Files.createDirectories(target.getParent());
            Files.write(target, bytes, StandardOpenOption.CREATE_NEW);
        } catch (java.nio.file.FileAlreadyExistsException e) {
            throw ApiException.conflict("FILE_EXISTS", "Upload a new file");
        } catch (IOException e) {
            throw new ApiException(500, "STORAGE_FAILED", "Could not save the file");
        }
    }

    public void verify(String key) {
        try {
            Path p = resolve(key);
            long size = Files.size(p);
            if (size <= 0 || size > 10 * 1024 * 1024 || !Files.isRegularFile(p)) throw new IOException();
        } catch (IOException e) {
            throw ApiException.badRequest("INVALID_UPLOAD", "Upload a supported file before submitting");
        }
    }

    public byte[] read(String key) {
        try {
            return Files.readAllBytes(resolve(key));
        } catch (IOException e) {
            throw ApiException.notFound("File");
        }
    }

    public String fileUrl(String key) {
        // Relative path so the mobile client resolves it against its configured API base URL.
        return "/v1/documents/file?key="
                + java.net.URLEncoder.encode(key, java.nio.charset.StandardCharsets.UTF_8);
    }

    public String contentTypeForKey(String key) {
        String lower = key == null ? "" : key.toLowerCase();
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
        if (lower.endsWith(".pdf")) return "application/pdf";
        return "application/octet-stream";
    }

    private Path resolve(String key) {
        Path target = root.resolve(key).normalize();
        if (!target.startsWith(root)) throw ApiException.badRequest("BAD_S3_KEY", "Invalid file key");
        return target;
    }
}
