package com.vpnexues.partner.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.web.dto.Dtos;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Looks up the bank name and branch for an IFSC code using a public IFSC API
 * (Razorpay's IFSC service by default). Results that were found are cached in
 * memory because IFSC-to-branch mappings are effectively static.
 */
@Service
public class IfscLookupService {
    private static final String DEFAULT_BASE_URL = "https://ifsc.razorpay.com";
    private static final String IFSC_PATTERN = "^[A-Z]{4}0[A-Z0-9]{6}$";
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final Duration REQUEST_TIMEOUT = Duration.ofSeconds(8);

    private final String baseUrl;
    private final HttpClient httpClient;
    private final Map<String, Dtos.IfscLookupResponse> cache = new ConcurrentHashMap<>();

    public IfscLookupService() {
        this(System.getProperty("app.ifsc-api-base-url",
                System.getenv().getOrDefault("APP_IFSC_API_BASE_URL", DEFAULT_BASE_URL)));
    }

    @Autowired
    public IfscLookupService(@Value("${app.ifsc-api-base-url:" + DEFAULT_BASE_URL + "}") String baseUrl) {
        this(baseUrl, HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(5))
                .followRedirects(HttpClient.Redirect.NORMAL)
                .build());
    }

    public IfscLookupService(String baseUrl, HttpClient httpClient) {
        String configured = baseUrl == null || baseUrl.isBlank() ? DEFAULT_BASE_URL : baseUrl.trim();
        this.baseUrl = configured.endsWith("/") ? configured.substring(0, configured.length() - 1) : configured;
        this.httpClient = httpClient;
    }

    public Dtos.IfscLookupResponse lookup(String rawIfsc) {
        String ifsc = normalize(rawIfsc);
        Dtos.IfscLookupResponse cached = cache.get(ifsc);
        if (cached != null) return cached;

        URI uri = URI.create(baseUrl + "/" + URLEncoder.encode(ifsc, StandardCharsets.UTF_8));
        HttpRequest request = HttpRequest.newBuilder(uri)
                .timeout(REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("User-Agent", "vpnexues-partner-api")
                .GET()
                .build();

        HttpResponse<String> response;
        try {
            response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new ApiException(503, "IFSC_LOOKUP_FAILED", "Could not verify this IFSC code. Please try again.");
        } catch (Exception e) {
            throw new ApiException(503, "IFSC_LOOKUP_FAILED", "Could not verify this IFSC code. Please try again.");
        }

        if (response.statusCode() == 404) {
            throw new ApiException(404, "IFSC_NOT_FOUND", "No bank found for this IFSC code");
        }
        if (response.statusCode() != 200) {
            throw new ApiException(503, "IFSC_LOOKUP_FAILED", "Could not verify this IFSC code. Please try again.");
        }

        try {
            JsonNode root = JSON.readTree(response.body());
            String bankName = firstText(root, "BANK", "BANKNAME", "bankName", "bank");
            String branch = firstText(root, "BRANCH", "branch");
            if (bankName.isBlank()) {
                throw new ApiException(404, "IFSC_NOT_FOUND", "No bank found for this IFSC code");
            }
            Dtos.IfscLookupResponse result = new Dtos.IfscLookupResponse(bankName, branch);
            cache.put(ifsc, result);
            return result;
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException(503, "IFSC_LOOKUP_FAILED", "Could not verify this IFSC code. Please try again.");
        }
    }

    private static String normalize(String rawIfsc) {
        if (rawIfsc == null || rawIfsc.trim().isEmpty()) {
            throw ApiException.badRequest("INVALID_IFSC", "Enter a valid IFSC");
        }
        String ifsc = rawIfsc.trim().toUpperCase(Locale.ROOT);
        if (!ifsc.matches(IFSC_PATTERN)) {
            throw ApiException.badRequest("INVALID_IFSC", "Enter a valid 11-character IFSC");
        }
        return ifsc;
    }

    private static String firstText(JsonNode node, String... keys) {
        if (node == null) return "";
        for (String key : keys) {
            JsonNode value = node.get(key);
            if (value != null && !value.isNull() && !value.asText().isBlank()) {
                return value.asText().trim();
            }
        }
        return "";
    }
}
