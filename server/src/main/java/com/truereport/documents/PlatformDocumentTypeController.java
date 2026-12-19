package com.truereport.documents;

import com.truereport.shared.error.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * R4-01: the Document Types management module is retired.
 *
 * <p>Every former endpoint keeps its path and method so old clients get an
 * explicit 410 Gone with the stable code {@value #CODE} instead of a 404.
 * The {@code platform_document_types} table stays read-only for history - the
 * existing report document rows keep serving by their stored type code - and
 * is dropped only in the M6 legacy cleanup once the evidence is collected
 * (reports-documents-redesign §4, M6-10 style).</p>
 */
@RestController
@RequestMapping("/api/v1/platform/document-types")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')")
public class PlatformDocumentTypeController {

    /** Stable error code callers can key on once the module is retired. */
    public static final String CODE = "DOCUMENT_TYPE_RETIRED";

    @GetMapping
    public void list() {
        throw retired();
    }

    @PostMapping
    public void create() {
        throw retired();
    }

    @PutMapping("/{id}")
    public void update(@PathVariable String id) {
        throw retired();
    }

    @PostMapping("/{id}/retire")
    public void retire(@PathVariable String id) {
        throw retired();
    }

    @PutMapping("/reorder")
    public void reorder() {
        throw retired();
    }

    private static ApiException retired() {
        return new ApiException(HttpStatus.GONE, CODE, "error.documentType.retired",
                "Document types are retired; the platform-managed set is read-only.");
    }
}
