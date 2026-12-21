package com.truereport.masterdata;

import com.truereport.masterdata.api.GuideImageDto;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.GuideImageRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.shared.uuid.UuidV7;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.firstNonBlank;

/**
 * ARCH-01 (spec C §19 "GuideImages"): guide-image catalogue and binary
 * handling, extracted verbatim from {@link MasterContentService}.
 *
 * <p>{@link MasterContentService.GuideImageContent} stays declared on the
 * facade because it is part of the controller-facing API; this service simply
 * returns it.</p>
 */
@Service
public class MasterGuideImageService {

    private static final long MAX_GUIDE_IMAGE_BYTES = 5L * 1024 * 1024;

    private final PlatformContentStore content;
    private final ObjectStorage objectStorage;
    private final FieldAuditService auditService;

    public MasterGuideImageService(PlatformContentStore content,
                                   ObjectStorage objectStorage,
                                   FieldAuditService auditService) {
        this.content = content;
        this.objectStorage = objectStorage;
        this.auditService = auditService;
    }

    @Transactional(readOnly = true)
    public List<GuideImageDto> listGuideImages() {
        return content.guideImages();
    }

    @Transactional
    public GuideImageDto uploadGuideImage(CurrentUser actor, MultipartFile file, String altEn,
                                          String licenceNote) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        if (file == null || file.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "FILE_REQUIRED",
                    "error.file.required", "A guide image file is required");
        }
        if (file.getSize() > MAX_GUIDE_IMAGE_BYTES) {
            throw new ApiException(HttpStatus.PAYLOAD_TOO_LARGE, "FILE_TOO_LARGE",
                    "error.file.tooLarge", "Guide image is too large");
        }
        String mime = file.getContentType() == null ? "" : file.getContentType().toLowerCase();
        if (!Set.of("image/png", "image/jpeg", "image/webp").contains(mime)) {
            throw new ApiException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "FILE_TYPE_INVALID",
                    "error.file.type", "Only PNG, JPEG and WebP guide images are allowed");
        }
        try {
            byte[] bytes = file.getBytes();
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(bytes);
            String key = "guide/" + UuidV7.generate() + "/" + safeFilename(file.getOriginalFilename());
            objectStorage.put(key, bytes, mime);
            GuideImageRow image = content.createGuideImage(key, hash, mime, bytes.length,
                    licenceNote, firstNonBlank(altEn, null),
                    Map.of(),
                    actor.userId());
            audit(actor, "MASTER_GUIDE_IMAGE_UPLOADED", "GUIDE_IMAGE",
                    UUID.fromString(image.id()), Map.of("mime", mime,
                            "bytes", Long.toString(image.bytes())));
            return content.toGuideDto(image);
        } catch (IOException | NoSuchAlgorithmException e) {
            throw new IllegalStateException("Unable to store guide image", e);
        }
    }

    @Transactional
    public GuideImageDto retireGuideImage(CurrentUser actor, UUID id) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        GuideImageRow image = content.guideImage(id.toString()).orElseThrow(ApiException::notFound);
        content.retireGuideImage(id.toString());
        audit(actor, "MASTER_GUIDE_IMAGE_RETIRED", "GUIDE_IMAGE", id, Map.of());
        return content.toGuideDto(new GuideImageRow(image.id(), image.storageKey(),
                image.contentHash(), image.mime(), image.bytes(), "RETIRED", image.licenceNote(),
                image.alt(), image.uploadedBy(), image.createdAt()));
    }

    @Transactional(readOnly = true)
    public MasterContentService.GuideImageContent guideImageContent(UUID id) {
        GuideImageRow image = content.guideImage(id.toString()).orElseThrow(ApiException::notFound);
        return new MasterContentService.GuideImageContent(
                image.mime(), objectStorage.get(image.storageKey()));
    }

    private String safeFilename(String filename) {
        String name = filename == null ? "image" : filename.replaceAll("[^A-Za-z0-9._-]", "_");
        return name.isBlank() ? "image" : name;
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
