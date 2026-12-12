package com.truereport.technician;

import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Pure validation rules for technician signatures (remediation QD-2).
 *
 * <p>The service layer maps the returned issue codes to {@code FieldIssue}s.
 * Kept free of Spring so the rules are unit-testable without a context.
 */
public final class SignatureRules {

    public static final Set<String> ALLOWED_MIMES = Set.of("image/png", "image/jpeg");
    public static final long MAX_BYTES = 1L * 1024 * 1024;
    public static final int MIN_NAME_LENGTH = 2;

    private SignatureRules() {
    }

    public record Violation(String field, String code) {
    }

    /** Structural checks that need no decoding: name, device, mime, presence. */
    public static List<Violation> checkRequest(String signerName, String deviceId,
                                               String mime, String signatureBase64) {
        List<Violation> violations = new ArrayList<>();
        if (signerName == null || signerName.isBlank()) {
            violations.add(new Violation("signerName", "REQUIRED"));
        } else if (signerName.trim().length() < MIN_NAME_LENGTH) {
            violations.add(new Violation("signerName", "NAME_TOO_SHORT"));
        }
        if (deviceId == null || deviceId.isBlank()) {
            violations.add(new Violation("deviceId", "REQUIRED"));
        }
        String normalized = mime == null ? "" : mime.trim().toLowerCase(Locale.ROOT);
        if (!ALLOWED_MIMES.contains(normalized)) {
            violations.add(new Violation("mime", "MIME_NOT_ALLOWED"));
        }
        if (signatureBase64 == null || signatureBase64.isBlank()) {
            violations.add(new Violation("signatureBase64", "REQUIRED"));
        }
        return violations;
    }

    /** Decodes the payload; returns the bytes or the issue code when rejected. */
    public sealed interface Decoded permits Decoded.Ok, Decoded.Rejected {
        record Ok(byte[] bytes) implements Decoded {
        }

        record Rejected(String code) implements Decoded {
        }
    }

    public static Decoded decode(String signatureBase64) {
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(signatureBase64);
        } catch (IllegalArgumentException exception) {
            return new Decoded.Rejected("BASE64_INVALID");
        }
        if (bytes.length == 0 || bytes.length > MAX_BYTES) {
            return new Decoded.Rejected("PAYLOAD_TOO_LARGE");
        }
        return new Decoded.Ok(bytes);
    }
}
