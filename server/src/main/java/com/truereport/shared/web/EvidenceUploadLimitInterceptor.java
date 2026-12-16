package com.truereport.shared.web;

import com.truereport.shared.error.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.util.Locale;

/**
 * M1-08 (decision #10): explicit byte cap for the binary evidence uploads.
 *
 * <p>{@code .../evidence/{id}/content} and {@code .../vehicle-photo/{id}/content}
 * bind the whole body to a {@code byte[]}, so neither the multipart limits nor
 * any other Spring limit applies to them. This interceptor runs before the
 * body is read and rejects a request whose declared Content-Length exceeds
 * {@code truereport.evidence.max-bytes} (env {@code EVIDENCE_MAX_BYTES},
 * default 50MB) with the standard 413 problem envelope. A body without a
 * Content-Length (chunked/streaming) is rejected with 411 rather than being
 * streamed unbounded into memory.
 */
@Component
public class EvidenceUploadLimitInterceptor implements HandlerInterceptor {

    static final String EVIDENCE_PATH_PREFIX = "/api/v1/technician/jobs/";
    static final String CONTENT_PATH_SUFFIX = "/content";

    private final long maxBytes;

    public EvidenceUploadLimitInterceptor(
            @Value("${truereport.evidence.max-bytes:52428800}") long maxBytes) {
        this.maxBytes = maxBytes;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response,
                             Object handler) {
        if (!isBinaryEvidenceUpload(request)) {
            return true;
        }
        long declared = request.getContentLengthLong();
        if (declared < 0) {
            throw new ApiException(HttpStatus.LENGTH_REQUIRED, "EVIDENCE_LENGTH_REQUIRED",
                    "error.evidence.lengthRequired",
                    "The evidence upload must declare a Content-Length");
        }
        if (declared > maxBytes) {
            throw new ApiException(HttpStatus.PAYLOAD_TOO_LARGE, "EVIDENCE_TOO_LARGE",
                    "error.evidence.tooLarge",
                    "The evidence upload is larger than " + maxBytes + " bytes");
        }
        return true;
    }

    /** PUT octet-stream to a technician job content path (evidence or vehicle photo). */
    static boolean isBinaryEvidenceUpload(HttpServletRequest request) {
        if (!"PUT".equalsIgnoreCase(request.getMethod())) {
            return false;
        }
        String contentType = request.getContentType();
        if (contentType == null || !contentType.toLowerCase(Locale.ROOT)
                .startsWith(MediaType.APPLICATION_OCTET_STREAM_VALUE)) {
            return false;
        }
        String uri = request.getRequestURI();
        return uri != null && uri.startsWith(EVIDENCE_PATH_PREFIX)
                && uri.endsWith(CONTENT_PATH_SUFFIX);
    }

    public long maxBytes() {
        return maxBytes;
    }
}
