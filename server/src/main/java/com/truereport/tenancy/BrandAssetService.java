package com.truereport.tenancy;

import com.truereport.media.EvidenceContentInspector;
import com.truereport.media.EvidenceContentInspector.Kind;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.storage.ObjectStorage;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * M4-01: organisation brand logo assets (M4-white-label §D/§E/§G).
 *
 * <p>Logos live in {@link ObjectStorage} under the organisation prefix
 * {@code orgs/{oid}/brand/logo.{png|jpg}}; the {@code organisations.logo_key}
 * column holds the key, never a public URL. Validation is server-side and
 * mirrors the evidence pipeline: png/jpg only v1 (SVG excluded, Q82), at most
 * 2 MB, at most 1024x1024 pixels, magic bytes must match the declared type and
 * the payload must decode. Reads are org-scoped: a stored key outside the
 * organisation's prefix is refused, so one tenant can never read another's
 * asset through this service.
 *
 * <p>A replacement writes the new key first and deletes the previous object
 * only after the transaction commits (synchronous delete, M4-01 choice in
 * §H), so a rolled-back update can never orphan the live logo.
 */
@Service
public class BrandAssetService {

    public static final long MAX_BYTES = 2L * 1024 * 1024;
    public static final int MAX_DIMENSION = 1024;
    public static final Set<String> ALLOWED_MIME_TYPES = Set.of("image/png", "image/jpeg");

    private final ObjectStorage storage;
    private final OrganisationRepository organisations;

    public BrandAssetService(ObjectStorage storage, OrganisationRepository organisations) {
        this.storage = storage;
        this.organisations = organisations;
    }

    /** Stored logo bytes with the content type derived from the key extension. */
    public record BrandLogo(byte[] content, String contentType) {
    }

    /**
     * Validates and stores a logo for the organisation, replacing any previous
     * one. Returns the stored object key (also saved on the organisation).
     */
    @Transactional
    public String saveLogo(UUID organisationId, String declaredContentType, byte[] content) {
        Organisation organisation = require(organisationId);
        String mime = declaredContentType == null
                ? "" : declaredContentType.trim().toLowerCase(Locale.ROOT);
        if (!ALLOWED_MIME_TYPES.contains(mime)) {
            throw invalidLogo("Logo must be image/png or image/jpeg");
        }
        if (content == null || content.length == 0 || content.length > MAX_BYTES) {
            throw invalidLogo("Logo must be between 1 byte and 2 MB");
        }
        List<String> problems = EvidenceContentInspector.inspect(Kind.PHOTO, mime, content);
        if (!problems.isEmpty()) {
            throw invalidLogo(String.join("; ", problems));
        }
        requireDimensions(content);
        String key = logoKey(organisationId, mime.equals("image/png") ? "png" : "jpg");
        String previous = organisation.getLogoKey();
        storage.put(key, content, mime);
        organisation.setLogoKey(key);
        organisations.save(organisation);
        if (previous != null && !previous.equals(key)) {
            deleteAfterCommit(previous);
        }
        return key;
    }

    /**
     * The organisation's logo, or empty when none is configured. The stored key
     * must stay inside this organisation's prefix.
     */
    @Transactional(readOnly = true)
    public Optional<BrandLogo> readLogo(UUID organisationId) {
        Organisation organisation = require(organisationId);
        String key = organisation.getLogoKey();
        if (key == null || key.isBlank()) {
            return Optional.empty();
        }
        if (!key.startsWith(orgPrefix(organisationId))) {
            throw new IllegalStateException("Brand logo key is outside the organisation prefix");
        }
        String contentType = contentTypeOf(key);
        if (contentType == null) {
            throw new IllegalStateException("Brand logo key has an unsupported extension");
        }
        return Optional.of(new BrandLogo(storage.get(key), contentType));
    }

    /** Clears the configured logo; the stored object goes away after commit. */
    @Transactional
    public void deleteLogo(UUID organisationId) {
        Organisation organisation = require(organisationId);
        String key = organisation.getLogoKey();
        if (key == null || key.isBlank()) {
            return;
        }
        organisation.setLogoKey(null);
        organisations.save(organisation);
        deleteAfterCommit(key);
    }

    /** Org-scoped storage prefix; every brand object of a tenant lives below it. */
    public static String orgPrefix(UUID organisationId) {
        return "orgs/" + organisationId + "/brand/";
    }

    public static String logoKey(UUID organisationId, String extension) {
        return orgPrefix(organisationId) + "logo." + extension;
    }

    private Organisation require(UUID organisationId) {
        if (organisationId == null) {
            throw ApiException.notFound();
        }
        return organisations.findById(organisationId).orElseThrow(ApiException::notFound);
    }

    private static void requireDimensions(byte[] content) {
        BufferedImage image;
        try {
            image = ImageIO.read(new ByteArrayInputStream(content));
        } catch (IOException exception) {
            throw invalidLogo("Logo cannot be decoded");
        }
        if (image == null) {
            throw invalidLogo("Logo cannot be decoded");
        }
        if (image.getWidth() > MAX_DIMENSION || image.getHeight() > MAX_DIMENSION) {
            throw invalidLogo("Logo must be at most 1024x1024 pixels");
        }
    }

    private static String contentTypeOf(String key) {
        if (key.endsWith(".png")) {
            return "image/png";
        }
        if (key.endsWith(".jpg")) {
            return "image/jpeg";
        }
        return null;
    }

    private static ApiException invalidLogo(String reason) {
        return ApiException.validation("LOGO_INVALID", "Invalid brand logo",
                List.of(new FieldIssue("logo", "LOGO_INVALID", "error.brand.logoInvalid",
                        reason, null)));
    }

    private void deleteAfterCommit(String key) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            storage.delete(key);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                storage.delete(key);
            }
        });
    }
}
