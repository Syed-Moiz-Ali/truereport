package com.truereport.tenancy.api;

import com.truereport.shared.web.TenantHostFilter;
import com.truereport.tenancy.BrandProfile;
import com.truereport.tenancy.BrandResolver;
import io.micrometer.core.instrument.MeterRegistry;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.util.Arrays;
import java.util.Objects;

/**
 * M4-05 public branding surface (M4-white-label §F/§J, Q81).
 *
 * <p>Pre-login clients and public report pages resolve a brand by slug - no
 * subdomain required, so this is independent of M4-04. Unknown or blank
 * slugs return the platform defaults with 200 and never 404: the endpoint
 * must not leak whether an organisation exists (§F). Only presentation fields
 * are exposed, the same data a public report page shows anyway (§J).
 *
 * <p>BRND-01: when the {@code slug} parameter is absent the tenant slug
 * resolved from the Host header by {@link TenantHostFilter} is used as a
 * fallback (an explicit parameter always wins, blank included). The host slug
 * is presentation metadata only - it selects a brand, never an identity.
 *
 * <p>The logo is served from the organisation prefix with the Q81 default:
 * public-read semantics, {@code Cache-Control: public, max-age=86400} and an
 * ETag; the content type comes from the stored (sniffed at upload) key and
 * {@code nosniff} keeps it from ever being active content.
 */
@RestController
@RequestMapping("/api/v1/public/branding")
public class PublicBrandingController {

    public record PublicBrandingDto(String brandName,
                                    String logoUrl,
                                    String primaryColor,
                                    String accentColor,
                                    String supportEmail) {
    }

    private static final CacheControl PUBLIC_DAY =
            CacheControl.maxAge(Duration.ofDays(1)).cachePublic();

    private final BrandResolver brands;
    private final MeterRegistry meterRegistry;

    public PublicBrandingController(BrandResolver brands, MeterRegistry meterRegistry) {
        this.brands = brands;
        this.meterRegistry = meterRegistry;
    }

    @GetMapping
    public ResponseEntity<PublicBrandingDto> branding(
            @RequestParam(required = false) String slug,
            @RequestAttribute(name = TenantHostFilter.SLUG_ATTRIBUTE, required = false)
            String hostSlug,
            @RequestHeader(value = HttpHeaders.IF_NONE_MATCH, required = false)
            String ifNoneMatch) {
        BrandProfile brand = brands.forSlug(slug != null ? slug : hostSlug);
        PublicBrandingDto dto = new PublicBrandingDto(brand.name(), brand.logoUrl(),
                brand.primaryColor(), brand.accentColor(), brand.supportEmail());
        String etag = etag("brand", brand.name(), brand.primaryColor(), brand.accentColor(),
                brand.supportEmail(), brand.slug(),
                brand.logoBytes() == null ? "" : Integer.toString(Arrays.hashCode(brand.logoBytes())));
        meterRegistry.counter("truereport.branding.public_fetches",
                "branded", String.valueOf(brand.branded())).increment();
        if (etag.equals(ifNoneMatch)) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .eTag(etag).cacheControl(PUBLIC_DAY).build();
        }
        return ResponseEntity.ok()
                .eTag(etag)
                .cacheControl(PUBLIC_DAY)
                .contentType(MediaType.APPLICATION_JSON)
                .body(dto);
    }

    @GetMapping("/logo")
    public ResponseEntity<byte[]> logo(
            @RequestParam(required = false) String slug,
            @RequestAttribute(name = TenantHostFilter.SLUG_ATTRIBUTE, required = false)
            String hostSlug,
            @RequestHeader(value = HttpHeaders.IF_NONE_MATCH, required = false)
            String ifNoneMatch) {
        BrandProfile brand = brands.forSlug(slug != null ? slug : hostSlug);
        if (!brand.hasLogo()) {
            return ResponseEntity.notFound().build();
        }
        byte[] bytes = brand.logoBytes();
        String etag = etag("logo", Integer.toString(Arrays.hashCode(bytes)),
                Integer.toString(bytes.length));
        if (etag.equals(ifNoneMatch)) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .eTag(etag).cacheControl(PUBLIC_DAY).build();
        }
        return ResponseEntity.ok()
                .eTag(etag)
                .cacheControl(PUBLIC_DAY)
                .header("X-Content-Type-Options", "nosniff")
                .contentType(MediaType.parseMediaType(brand.logoMime()))
                .body(bytes);
    }

    /** Weak ETag over the presentation fields; changes whenever the brand does. */
    private static String etag(String kind, String... parts) {
        return "W/\"" + kind + "-" + Integer.toHexString(Objects.hash((Object[]) parts))
                + "\"";
    }
}
