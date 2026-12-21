package com.truereport.reports;

import com.truereport.shared.storage.ObjectStorage;
import com.truereport.tenancy.BrandProfile;
import com.truereport.tenancy.BrandResolver;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;
import org.thymeleaf.context.Context;
import org.thymeleaf.spring6.SpringTemplateEngine;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Matcher;

@Service
public class ReportPdfService {

    private final SpringTemplateEngine templateEngine;
    private final ReportViewMapper viewMapper;
    private final ReportFonts fonts;
    private final PdfRenderer renderer;
    private final ObjectStorage storage;
    private final BrandResolver brands;

    public ReportPdfService(SpringTemplateEngine templateEngine, ReportViewMapper viewMapper,
                            ReportFonts fonts, PdfRenderer renderer, ObjectStorage storage,
                            BrandResolver brands) {
        this.templateEngine = templateEngine;
        this.viewMapper = viewMapper;
        this.fonts = fonts;
        this.renderer = renderer;
        this.storage = storage;
        this.brands = brands;
    }

    public byte[] render(ReportVersion version, List<EvidenceDerivative> derivatives) throws Exception {
        return render(version, derivatives, null);
    }

    public byte[] render(ReportVersion version, List<EvidenceDerivative> derivatives,
                         String customerName) throws Exception {
        return render(version, derivatives, customerName, null, null);
    }

    public byte[] render(ReportVersion version, List<EvidenceDerivative> derivatives,
                         String customerName, byte[] heroPhoto, String heroMime)
            throws Exception {
        return render(version, derivatives, customerName, heroPhoto, heroMime, null);
    }

    /**
     * @param pageLanguage page-chrome language for the printed document;
     *                     {@code null} keeps the snapshot's own language.
     */
    public byte[] render(ReportVersion version, List<EvidenceDerivative> derivatives,
                         String customerName, byte[] heroPhoto, String heroMime,
                         String pageLanguage) throws Exception {
        Map<String, Object> root = viewMapper.printPage(version, derivatives, customerName,
                heroPhoto, heroMime, pageLanguage);
        Map<UUID, EvidenceDerivative> byId = new LinkedHashMap<>();
        for (EvidenceDerivative derivative : derivatives) {
            if (derivative.getPurpose().equals("PUBLIC_FULL")) {
                byId.put(derivative.getId(), derivative);
            }
        }
        addDataUris((List<Map<String, Object>>) root.get("keyFindings"), byId, storage);
        for (Object rawCategory : (List<?>) root.get("categories")) {
            Map<String, Object> category = (Map<String, Object>) rawCategory;
            addDataUris((List<Map<String, Object>>) category.get("items"), byId, storage);
        }
        addDataUrisToPhotos((List<Map<String, Object>>) root.get("vehicleShowcase"), byId, storage);
        root.put("brand", brands.forWorkshop(version.getWorkshopId()).templateModel());
        root.put("fontCss", fonts.fontCss());
        Context context = new Context();
        context.setVariable("r", root);
        String html = templateEngine.process("report/print-report", context);
        return renderer.render(html);
    }

    /**
     * Renders the exact public report page to PDF. The HTML is the same
     * template the browser shows; assets and evidence are embedded so Chromium
     * can print it from a temporary file, and print CSS turns the interactive
     * page into an A4 document.
     *
     * @param page the publicPage model for the requested UI language
     */
    public byte[] renderPublicPage(Map<String, Object> page, String token,
                                   List<EvidenceDerivative> derivatives,
                                   byte[] heroPhoto, String heroMime) throws Exception {
        Context context = new Context();
        context.setVariable("r", page);
        context.setVariable("token", token);
        context.setVariable("languages", List.of());
        context.setVariable("activeLanguage", null);
        String html = templateEngine.process("report/public-report", context);

        String css = new String(new ClassPathResource("public-report/report.css")
                .getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        css = css.replaceAll("(?s)@font-face\\s*\\{[^}]*\\}", "");
        css = fonts.publicFontCss() + css;

        html = html.replaceAll("(?s)<link[^>]*rel=\"preload\"[^>]*>", "");
        html = html.replaceAll("(?s)<link[^>]*rel=\"stylesheet\"[^>]*>",
                Matcher.quoteReplacement("<style>" + css + "</style>"));
        html = html.replaceAll("(?s)<script[^>]*>.*?</script>", "");
        html = html.replace("loading=\"lazy\"", "loading=\"eager\"");
        html = embedPublicImages(html, page, token, derivatives, heroPhoto, heroMime);
        return renderer.render(html);
    }

    private String embedPublicImages(String html, Map<String, Object> page, String token,
                                     List<EvidenceDerivative> derivatives,
                                     byte[] heroPhoto, String heroMime) {
        Map<String, String> byId = new HashMap<>();
        for (EvidenceDerivative derivative : derivatives) {
            if (!"PUBLIC_FULL".equals(derivative.getPurpose()) || derivative.getId() == null) {
                continue;
            }
            byte[] bytes = storage.get(derivative.getStorageKey());
            if (bytes == null || bytes.length == 0) {
                continue;
            }
            String mime = derivative.getMime() == null ? "image/jpeg" : derivative.getMime();
            byId.put(derivative.getId().toString(),
                    "data:" + mime + ";base64," + Base64.getEncoder().encodeToString(bytes));
        }

        if (token != null) {
            for (Map.Entry<String, String> entry : byId.entrySet()) {
                String id = entry.getKey();
                String dataUri = entry.getValue();
                html = html.replace("src=\"/r/" + token + "/photo/" + id + "\"",
                        "src=\"" + dataUri + "\"");
                html = html.replace("src=\"/report/" + token + "/photo/" + id + "\"",
                        "src=\"" + dataUri + "\"");
            }
            if (heroPhoto != null && heroPhoto.length > 0) {
                String heroMimeValue = heroMime == null || heroMime.isBlank()
                        ? "image/jpeg" : heroMime;
                String heroUri = "data:" + heroMimeValue + ";base64,"
                        + Base64.getEncoder().encodeToString(heroPhoto);
                html = html.replace("src=\"/r/" + token + "/vehicle-photo\"",
                        "src=\"" + heroUri + "\"");
                html = html.replace("src=\"/report/" + token + "/vehicle-photo\"",
                        "src=\"" + heroUri + "\"");
            }
        }

        try {
            byte[] map = new ClassPathResource("public-report/vehicle-map-base.png")
                    .getInputStream().readAllBytes();
            String mapUri = "data:image/png;base64," + Base64.getEncoder().encodeToString(map);
            html = html.replace("src=\"/r/assets/vehicle-map-base.png\"",
                    "src=\"" + mapUri + "\"");
            html = html.replace("src=\"/report/assets/vehicle-map-base.png\"",
                    "src=\"" + mapUri + "\"");
        } catch (Exception ignored) {
            // The map is decorative; the PDF still renders without it.
        }

        Object heroUrl = page.get("heroPhotoUrl");
        if (heroUrl != null && !String.valueOf(heroUrl).isBlank() && heroPhoto == null) {
            html = html.replace("src=\"" + heroUrl + "\"", "src=\"\"");
        }
        html = embedBrandLogo(html, page);
        return html;
    }

    /**
     * Chromium prints from a temporary file, so the public logo URL cannot be
     * fetched: the same bytes travel as a data URI instead (the browser page
     * keeps the cacheable URL).
     */
    private String embedBrandLogo(String html, Map<String, Object> page) {
        if (!(page.get("brand") instanceof Map<?, ?> brand)) {
            return html;
        }
        Object logoUrl = brand.get("logoUrl");
        Object logoDataUri = brand.get("logoDataUri");
        if (logoUrl == null || logoDataUri == null) {
            return html;
        }
        return html.replace("src=\"" + logoUrl + "\"", "src=\"" + logoDataUri + "\"");
    }

    static void addDataUris(List<Map<String, Object>> items,
                              Map<UUID, EvidenceDerivative> byId, ObjectStorage storage) {
        if (items == null) {
            return;
        }
        for (Map<String, Object> item : items) {
            addDataUrisToPhotos((List<Map<String, Object>>) item.get("photos"), byId, storage);
        }
    }

    /**
     * Embeds each photo's derivative bytes as a data URI. Photo ids are either
     * the derivative UUID (item photos) or {@code "photo-<uuid>"} (gallery
     * showcase); photos without a resolvable derivative are left for the
     * template's {@code imageUrl} fallback.
     */
    static void addDataUrisToPhotos(List<Map<String, Object>> photos,
                                     Map<UUID, EvidenceDerivative> byId, ObjectStorage storage) {
        if (photos == null) {
            return;
        }
        for (Map<String, Object> photo : photos) {
            UUID id = derivativeId(photo.get("id"));
            if (id == null) {
                continue;
            }
            EvidenceDerivative derivative = byId.get(id);
            if (derivative == null) {
                continue;
            }
            byte[] bytes = storage.get(derivative.getStorageKey());
            photo.put("dataUri", "data:" + derivative.getMime() + ";base64,"
                    + Base64.getEncoder().encodeToString(bytes));
        }
    }

    private static UUID derivativeId(Object raw) {
        if (raw instanceof UUID uuid) {
            return uuid;
        }
        if (raw instanceof String text && text.startsWith("photo-")) {
            try {
                return UUID.fromString(text.substring("photo-".length()));
            } catch (IllegalArgumentException ignored) {
                return null;
            }
        }
        return null;
    }
}
