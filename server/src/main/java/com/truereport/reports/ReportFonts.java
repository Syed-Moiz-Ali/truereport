package com.truereport.reports;

import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.util.Base64;

@Component
public class ReportFonts {

    public String fontCss() {
        return "@font-face{font-family:'TR Arabic';src:url(data:font/ttf;base64," + data("fonts/NotoNaskhArabic-Regular.ttf")
                + ") format('truetype');font-display:block}"
                + "@font-face{font-family:'TR Sans';src:url(data:font/ttf;base64," + data("fonts/NotoSans-Regular.ttf")
                + ") format('truetype');font-display:block}"
                + "@font-face{font-family:'TR CJK';src:url(data:font/otf;base64," + data("fonts/NotoSansSC-Regular.otf")
                + ") format('opentype');font-display:block}";
    }

    /** Font faces used by the public report UI, embedded for Chromium PDF rendering. */
    public String publicFontCss() {
        return face("Plus Jakarta Sans", 400, "fonts/PlusJakartaSans-Regular.ttf")
                + face("Plus Jakarta Sans", 500, "fonts/PlusJakartaSans-Medium.ttf")
                + face("Plus Jakarta Sans", 600, "fonts/PlusJakartaSans-SemiBold.ttf")
                + face("Plus Jakarta Sans", 700, "fonts/PlusJakartaSans-Bold.ttf")
                + face("Plus Jakarta Sans", 800, "fonts/PlusJakartaSans-ExtraBold.ttf")
                + face("Noto Sans Arabic", 400, "fonts/NotoSansArabic-Regular.ttf")
                + face("Noto Sans Arabic", 500, "fonts/NotoSansArabic-Medium.ttf")
                + face("Noto Sans Arabic", 600, "fonts/NotoSansArabic-SemiBold.ttf")
                + face("Noto Sans Arabic", 700, "fonts/NotoSansArabic-Bold.ttf");
    }

    private String face(String family, int weight, String path) {
        return "@font-face{font-family:'" + family + "';font-weight:" + weight
                + ";src:url(data:font/ttf;base64," + data(path)
                + ") format('truetype');font-display:block}";
    }

    private String data(String path) {
        try {
            ClassPathResource resource = new ClassPathResource("public-report/" + path);
            return Base64.getEncoder().encodeToString(resource.getInputStream().readAllBytes());
        } catch (IOException exception) {
            throw new IllegalStateException("Bundled font is missing: " + path, exception);
        }
    }
}
