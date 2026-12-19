package com.truereport.reports.api;

import com.truereport.reports.PublicReportService;
import com.truereport.reports.ReportLanguageCatalog;
import com.truereport.reports.ReportMessages;
import jakarta.annotation.security.PermitAll;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.servlet.ModelAndView;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

@Controller
@PermitAll
public class PublicReportController {

    private final PublicReportService service;
    private final ReportLanguageCatalog languages;

    public PublicReportController(PublicReportService service, ReportLanguageCatalog languages) {
        this.service = service;
        this.languages = languages;
    }

    @GetMapping({"/r/unavailable", "/report/unavailable"})
    public ModelAndView unavailable(@RequestParam(required = false) String lang) {
        String requested = languages.resolve(lang);
        String language = requested == null ? languages.defaultLanguage() : requested;
        Map<String, Object> model = new LinkedHashMap<>();
        model.put("labels", ReportMessages.labels(language));
        model.put("lang", language);
        model.put("dir", direction(language));
        return new ModelAndView("report/unavailable", model);
    }

    @GetMapping({"/r/{token}", "/report/{token}"})
    public ModelAndView page(@PathVariable String token,
                             @RequestParam(required = false) String lang,
                             HttpServletResponse response) {
        // A published snapshot keeps its frozen content language. ?lang= only
        // switches the page chrome (labels, dates, layout direction).
        String requested = languages.resolve(lang);
        PublicReportService.Resolution resolution = service.resolve(token, requested);
        response.setStatus(PublicReportService.statusFor(resolution.status()).value());
        response.setCharacterEncoding(java.nio.charset.StandardCharsets.UTF_8.name());
        String language = requested == null ? languages.defaultLanguage() : requested;
        if (resolution.status() == PublicReportService.Status.ACTIVE) {
            Object resolvedLanguage = resolution.resolved().page().get("lang");
            if (resolvedLanguage != null && !resolvedLanguage.toString().isBlank()) {
                language = resolvedLanguage.toString();
            }
        }
        Map<String, Object> model = new LinkedHashMap<>();
        model.put("labels", ReportMessages.labels(language));
        model.put("lang", language);
        model.put("dir", direction(language));
        model.put("languages", languages.options());
        model.put("activeLanguage", language);
        if (resolution.status() == PublicReportService.Status.ACTIVE) {
            model.put("r", resolution.resolved().page());
            model.put("token", token);
            return new ModelAndView("report/public-report", model);
        }
        if (resolution.status() == PublicReportService.Status.TEMPORARY) {
            return new ModelAndView("report/temporarily-unavailable", model);
        }
        if (resolution.status() == PublicReportService.Status.GONE) {
            return new ModelAndView("report/gone", model);
        }
        return new ModelAndView("report/unavailable", model);
    }

    @GetMapping({"/r/{token}/photo/{derivativeId}", "/report/{token}/photo/{derivativeId}"})
    public ResponseEntity<byte[]> photo(@PathVariable String token, @PathVariable UUID derivativeId) {
        return service.photo(token, derivativeId)
                .map(photo -> ResponseEntity.ok()
                        .contentType(MediaType.parseMediaType(photo.mime()))
                        .cacheControl(CacheControl.noStore())
                        .body(photo.bytes()))
                .orElseGet(() -> emptyFor(token));
    }

    @GetMapping({"/r/{token}/video/{derivativeId}", "/report/{token}/video/{derivativeId}"})
    public ResponseEntity<byte[]> video(@PathVariable String token, @PathVariable UUID derivativeId) {
        return service.video(token, derivativeId)
                .map(video -> ResponseEntity.ok()
                        .contentType(MediaType.parseMediaType(video.mime()))
                        .cacheControl(CacheControl.noStore())
                        .body(video.bytes()))
                .orElseGet(() -> emptyFor(token));
    }

    @GetMapping({"/r/{token}/pdf", "/report/{token}/pdf"})
    public ResponseEntity<byte[]> pdf(@PathVariable String token,
                                      @RequestParam(required = false) String lang) {
        String requested = languages.resolve(lang);
        String fileName = requested == null
                ? "inspection-report.pdf"
                : "inspection-report-" + requested + ".pdf";
        return service.pdf(token, requested)
                .map(bytes -> ResponseEntity.ok()
                        .contentType(MediaType.APPLICATION_PDF)
                        .cacheControl(CacheControl.noStore())
                        .header(HttpHeaders.CONTENT_DISPOSITION,
                                ContentDisposition.attachment()
                                        .filename(fileName).build().toString())
                        .body(bytes))
                .orElseGet(() -> emptyFor(token));
    }

    /**
     * R2-02: one customer-shared DOCUMENT evidence file. The document id is
     * not enough on its own - {@code expires} and {@code sig} must verify for
     * this token and this document, so a link can never be widened or replayed.
     */
    @GetMapping({"/r/{token}/documents/{documentId}", "/report/{token}/documents/{documentId}"})
    public ResponseEntity<byte[]> document(@PathVariable String token,
                                           @PathVariable UUID documentId,
                                           @RequestParam(required = false) String expires,
                                           @RequestParam(required = false) String sig) {
        return service.document(token, documentId, expires, sig)
                .map(document -> {
                    MediaType type;
                    try {
                        type = MediaType.parseMediaType(document.mime());
                    } catch (RuntimeException exception) {
                        type = MediaType.APPLICATION_OCTET_STREAM;
                    }
                    ContentDisposition disposition = "image".equals(type.getType())
                            ? ContentDisposition.inline()
                                    .filename(document.filename(), java.nio.charset.StandardCharsets.UTF_8)
                                    .build()
                            : ContentDisposition.attachment()
                                    .filename(document.filename(), java.nio.charset.StandardCharsets.UTF_8)
                                    .build();
                    return ResponseEntity.ok()
                            .contentType(type)
                            .cacheControl(CacheControl.noStore())
                            .header(HttpHeaders.CONTENT_DISPOSITION, disposition.toString())
                            .header("X-Content-Type-Options", "nosniff")
                            .body(document.bytes());
                })
                .orElseGet(() -> emptyFor(token));
    }

    @GetMapping({"/r/{token}/vehicle-photo", "/report/{token}/vehicle-photo"})
    public ResponseEntity<byte[]> vehiclePhoto(@PathVariable String token) {
        return service.vehiclePhoto(token)
                .map(photo -> ResponseEntity.ok()
                        .contentType(MediaType.parseMediaType(photo.mime()))
                        .cacheControl(CacheControl.noStore())
                        .body(photo.bytes()))
                .orElseGet(() -> emptyFor(token));
    }

    /**
     * Binary/PDF misses stay bodyless: 410 when the token identifies a known
     * but revoked/rotated/expired link, 404 otherwise (unknown token or a
     * missing derivative on a live link).
     */
    private ResponseEntity<byte[]> emptyFor(String token) {
        return service.resolve(token, null).status() == PublicReportService.Status.GONE
                ? ResponseEntity.status(org.springframework.http.HttpStatus.GONE).build()
                : ResponseEntity.notFound().build();
    }

    private static String direction(String language) {
        return language != null && (language.equals("ar") || language.startsWith("ar-"))
                ? "rtl" : "ltr";
    }
}
