package com.truereport.demo;

import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.jobs.PlatformJobStore;
import com.truereport.jobs.PlatformJobStore.JobRow;
import com.truereport.jobs.WorkshopJobAdminService;
import com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.seed.DefaultChecklistSeeder;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.api.TechnicianDtos.AssessmentRequest;
import com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest;
import com.truereport.technician.api.TechnicianDtos.ChecklistItemDto;
import com.truereport.technician.api.TechnicianDtos.CompleteRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceCompleteRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceInitRequest;
import com.truereport.technician.api.TechnicianDtos.EvidenceRuleDto;
import com.truereport.technician.api.TechnicianDtos.MeasurementBandDto;
import com.truereport.technician.api.TechnicianDtos.MeasurementDto;
import com.truereport.technician.api.TechnicianDtos.SignatureRequest;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationMembership;
import com.truereport.tenancy.OrganisationMembershipRepository;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.OrganisationService;
import com.truereport.tenancy.OrganisationService.ProvisionInput;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * M7-04: the labelled sales demo tenant (M7-go-to-market Ã‚Â§E/Ã‚Â§G.5/Ã‚Â§H).
 *
 * <p>Provision-or-refresh of ONE reserved organisation: the organisation, its
 * branch, a workshop admin and a technician (credentials come from
 * {@code DEMO_SEED_PASSWORD} only - public-by-design per Ã‚Â§J, never committed),
 * the default checklist template and a small set of jobs spanning the
 * lifecycle: DRAFT, SCHEDULED, ASSIGNED and one fully inspected job that is
 * approved (so a report version exists for the reports screen).
 *
 * <p>The demo org is identified by {@code organisations.is_demo} (Q96
 * resolution: the column, not the slug). Refresh wipes ONLY rows owned by the
 * demo organisation's branches - the guard re-checks the flag before every
 * delete - and then reseeds, so a second run produces the same counts. The
 * demo tenant is excluded from billing meters ({@code UsageService}) and the
 * suspension sweep, and its audit trail is kept (append-only evidence).
 */
@Service
public class DemoOrgService {

    private static final Logger LOG = LoggerFactory.getLogger(DemoOrgService.class);

    /** Result of one provision/refresh run. */
    public record DemoRefreshResult(String organisationId, String branchId, int jobs,
                                    int reportVersions, int templates) {
    }

    private final OrganisationRepository organisations;
    private final WorkshopRepository workshops;
    private final UserRepository users;
    private final OrganisationMembershipRepository orgMemberships;
    private final WorkshopMembershipRepository workshopMemberships;
    private final OrganisationService organisationService;
    private final PasswordEncoder passwordEncoder;
    private final DefaultChecklistSeeder checklist;
    private final WorkshopJobAdminService jobAdmin;
    private final TechnicianInspectionService technician;
    private final PlatformJobStore jobStore;
    private final DemoOrgWiper wiper;
    private final JdbcTemplate jdbc;

    private final String slug;
    private final String organisationName;
    private final String branchName;
    private final String adminEmail;
    private final String technicianEmail;
    private final String password;

    public DemoOrgService(OrganisationRepository organisations,
                          WorkshopRepository workshops,
                          UserRepository users,
                          OrganisationMembershipRepository orgMemberships,
                          WorkshopMembershipRepository workshopMemberships,
                          OrganisationService organisationService,
                          PasswordEncoder passwordEncoder,
                          DefaultChecklistSeeder checklist,
                          WorkshopJobAdminService jobAdmin,
                          TechnicianInspectionService technician,
                          PlatformJobStore jobStore,
                          DemoOrgWiper wiper,
                          JdbcTemplate jdbc,
                          @Value("${truereport.demo.slug:demo}") String slug,
                          @Value("${truereport.demo.name:Demo}") String organisationName,
                          @Value("${truereport.demo.branch-name:Demo Workshop}") String branchName,
                          @Value("${truereport.demo.admin-email:demo.admin@demo.truereport.test}")
                          String adminEmail,
                          @Value("${truereport.demo.technician-email:demo.tech@demo.truereport.test}")
                          String technicianEmail,
                          @Value("${truereport.demo.password:}") String password) {
        this.organisations = organisations;
        this.workshops = workshops;
        this.users = users;
        this.orgMemberships = orgMemberships;
        this.workshopMemberships = workshopMemberships;
        this.organisationService = organisationService;
        this.passwordEncoder = passwordEncoder;
        this.checklist = checklist;
        this.jobAdmin = jobAdmin;
        this.technician = technician;
        this.jobStore = jobStore;
        this.wiper = wiper;
        this.jdbc = jdbc;
        this.slug = slug.trim();
        this.organisationName = organisationName.trim();
        this.branchName = branchName.trim();
        this.adminEmail = adminEmail.trim();
        this.technicianEmail = technicianEmail.trim();
        this.password = password == null ? "" : password;
    }

    /**
     * Provision-or-refresh, called by the weekly scheduler and the platform
     * refresh endpoint. Not transactional as a whole: the wipe is one
     * transaction and every seeded job runs in the job service's own
     * transaction. A failed step therefore leaves a demo the next refresh
     * repairs (the wipe always runs first and every step is re-runnable), and
     * no step can touch a non-demo organisation.
     */
    public DemoRefreshResult refresh() {
        if (password.isBlank()) {
            throw ApiException.conflict("DEMO_NOT_CONFIGURED",
                    "DEMO_SEED_PASSWORD is not configured");
        }
        Organisation organisation = ensureOrganisation();
        Workshop branch = ensureBranch(organisation);
        User admin = ensureDemoUser(adminEmail, "Demo Admin");
        User tech = ensureDemoUser(technicianEmail, "Demo Technician");
        ensureMemberships(organisation, branch, admin, tech);

        wiper.wipe(organisation.getId());

        CurrentUser adminActor = workshopActor(admin, organisation, branch);
        CurrentUser techActor = technicianActor(tech, organisation, branch);
        checklist.seedDefaultChecklist();
        List<String> templateIds = jobAdmin.availableTemplates(adminActor).stream()
                .map(template -> template.versionId()).toList();
        if (templateIds.isEmpty()) {
            throw new IllegalStateException(
                    "Demo refresh needs a published platform template");
        }
        String templateId = templateIds.get(0);

        createJob(adminActor, templateId, "Demo - draft", "+971501000011",
                "1HGBH41JXMN109186", "Toyota", "Corolla", 2024, "DXB-DM01", 12500,
                null, null);
        createJob(adminActor, templateId, "Demo - scheduled", "+971501000012",
                "1HGBH41JXMN109187", "Nissan", "Patrol", 2023, "DXB-DM02", 34800,
                LocalDateTime.now(ZoneOffset.UTC).plusDays(1).withHour(6).withMinute(0)
                        .withSecond(0).withNano(0).toString(),
                null);
        String assignedJob = createJob(adminActor, templateId, "Demo - assigned",
                "+971501000013", "1HGBH41JXMN109188", "Ford", "Explorer", 2022,
                "DXB-DM03", 76300, null, tech.getId().toString());

        boolean completed = driveInspection(adminActor, techActor, assignedJob);
        if (!completed) {
            LOG.warn("Demo refresh: the completed demo job stayed before PENDING_REVIEW; "
                    + "the demo still has draft/scheduled/assigned jobs");
        }

        return new DemoRefreshResult(organisation.getId().toString(),
                branch.getId().toString(), count("platform_jobs", branch.getId()),
                count("platform_report_versions", branch.getId()), templateIds.size());
    }


    // ------------------------------------------------------------ org/branch/users

    private Organisation ensureOrganisation() {
        Organisation bySlug = organisations.findBySlug(slug).orElse(null);
        if (bySlug != null && !bySlug.isDemo()) {
            // Never hijack a real organisation that happens to use the slug.
            throw new IllegalStateException("Organisation " + slug
                    + " exists and is not the demo organisation");
        }
        Organisation byFlag = organisations.findFirstByIsDemoTrue().orElse(null);
        if (byFlag != null) {
            if (!slug.equals(byFlag.getSlug())) {
                LOG.warn("Demo organisation {} is identified by is_demo with slug {} "
                        + "(configured {})", byFlag.getId(), byFlag.getSlug(), slug);
            }
            return byFlag;
        }
        var created = organisationService.provision(
                new ProvisionInput(organisationName, slug, "Asia/Dubai", null, null,
                        branchName, adminEmail, "Demo Admin", password),
                null, null);
        Organisation organisation = organisations.findById(created.organisation().id())
                .orElseThrow();
        organisation.setDemo(true);
        return organisations.save(organisation);
    }

    private Workshop ensureBranch(Organisation organisation) {
        return workshops.findByOrganisationId(organisation.getId()).stream().findFirst()
                .orElseGet(() -> {
                    Workshop branch = new Workshop(branchName);
                    branch.setOrganisationId(organisation.getId());
                    branch.setTimezone(organisation.getTimezone());
                    return workshops.save(branch);
                });
    }

    private User ensureDemoUser(String email, String displayName) {
        User user = users.findByEmailNormalized(User.normalizeEmail(email)).orElse(null);
        if (user == null) {
            user = new User(email, passwordEncoder.encode(password), displayName);
            user.setStatus(UserStatus.ACTIVE);
            return users.save(user);
        }
        if (user.isPlatformAdmin()) {
            throw new IllegalStateException(
                    "Demo user email " + email + " belongs to a platform admin");
        }
        user.setStatus(UserStatus.ACTIVE);
        // Public-by-design credentials (Ã‚Â§J): every refresh restores the demo password.
        if (!passwordEncoder.matches(password, user.getPasswordHash())) {
            user.setPasswordHash(passwordEncoder.encode(password));
        }
        return users.save(user);
    }

    private void ensureMemberships(Organisation organisation, Workshop branch, User admin,
                                   User tech) {
        if (orgMemberships.findByOrganisationIdAndUserId(organisation.getId(), admin.getId())
                .isEmpty()) {
            orgMemberships.save(new OrganisationMembership(
                    organisation.getId(), admin.getId(), "ORG_OWNER", true));
        }
        if (workshopMemberships.findByWorkshopIdAndUserId(branch.getId(), admin.getId())
                .isEmpty()) {
            workshopMemberships.save(new WorkshopMembership(
                    branch.getId(), admin.getId(), WorkshopRole.WORKSHOP_ADMIN, true));
        }
        if (workshopMemberships.findByWorkshopIdAndUserId(branch.getId(), tech.getId())
                .isEmpty()) {
            workshopMemberships.save(new WorkshopMembership(
                    branch.getId(), tech.getId(), WorkshopRole.TECHNICIAN, true));
        }
    }

    private CurrentUser workshopActor(User user, Organisation organisation, Workshop branch) {
        return new CurrentUser(user.getId(), user.getEmail(), "WORKSHOP_ADMIN",
                branch.getId(), null, organisation.getId(), "WORKSHOP", "ORG_OWNER",
                Set.of(branch.getId()));
    }

    private CurrentUser technicianActor(User user, Organisation organisation, Workshop branch) {
        return new CurrentUser(user.getId(), user.getEmail(), "TECHNICIAN",
                branch.getId(), null, organisation.getId(), "WORKSHOP", null,
                Set.of(branch.getId()));
    }

    // ---------------------------------------------------------------- content

    private String createJob(CurrentUser admin, String templateId, String customerName,
                             String phone, String vin, String make, String model, Integer year,
                             String plate, Integer odometer, String scheduledAt,
                             String technicianId) {
        return jobAdmin.create(admin, new CreateJobRequest(templateId, customerName, phone,
                null, vin, make, model, year, plate, odometer, "KM", "AUTOMATIC", "PETROL",
                "en", scheduledAt, technicianId, true,
                scheduledAt == null ? null : 60, null), null).id();
    }

    /**
     * Drives the assigned demo job through the real technician flow (accept,
     * assess every pinned item with its required evidence, sign, complete) and
     * approves it, so the reports screen has an approved report version.
     * Stops at the first step the demo environment cannot satisfy and keeps
     * the job in its reached state instead of failing the whole refresh.
     */
    private boolean driveInspection(CurrentUser admin, CurrentUser tech, String jobId) {
        try {
            JobRow job = jobStore.findJob(tech.workshopId().toString(), jobId).orElseThrow();
            technician.decideAssignment(tech, jobId,
                    new AssignmentDecisionRequest(job.version(), null), true);
            var pinned = technician.checklist(tech, jobId);
            int revision = 1;
            int variant = 0;
            for (ChecklistItemDto item : pinned.items()) {
                variant = assessItem(tech, jobId, item, revision++, variant);
            }
            technician.signature(tech, jobId, new SignatureRequest(
                    "Demo Technician", "demo-device", "DRAWN",
                    Base64.getEncoder().encodeToString(signaturePng()), "image/png"), null);
            technician.complete(tech, jobId, new CompleteRequest((long) revision), null);
            JobRow pending = jobStore.findJob(tech.workshopId().toString(), jobId).orElseThrow();
            jobAdmin.approve(admin, jobId,
                    new ApproveJobRequest("Demo data", null, pending.version()), null);
            return true;
        } catch (RuntimeException exception) {
            LOG.warn("Demo refresh: inspection flow stopped for job {}: {}", jobId,
                    exception.getMessage());
            return false;
        }
    }

    private int assessItem(CurrentUser tech, String jobId, ChecklistItemDto item, int revision,
                           int variant) {
        String result = item.resultOptions().contains("NO_ISSUE_OBSERVED")
                ? "NO_ISSUE_OBSERVED"
                : item.resultOptions().isEmpty() ? null : item.resultOptions().get(0);
        List<MeasurementDto> measurements = new ArrayList<>();
        if (!item.measurementBands().isEmpty()) {
            String preferred = result;
            MeasurementBandDto band = item.measurementBands().stream()
                    .filter(candidate -> candidate.resultCode().equals(preferred))
                    .findFirst().orElse(item.measurementBands().get(0));
            result = band.resultCode();
            int required = item.multiPoint() ? 2 : 1;
            for (int i = 0; i < required; i++) {
                String valueIndex = item.multiPointIndexes() == null
                        || item.multiPointIndexes().isEmpty() ? null
                        : item.multiPointIndexes().get(
                                Math.min(i, item.multiPointIndexes().size() - 1));
                measurements.add(new MeasurementDto(band.fieldCode(), valueIndex,
                        midway(band.minValue(), band.maxValue()), band.unitCode()));
            }
        }
        for (EvidenceRuleDto rule : item.evidenceRules()) {
            if (!rule.resultCode().equals(result)) {
                continue;
            }
            for (int i = 0; i < rule.minPhotos(); i++) {
                variant = uploadEvidence(tech, jobId, item.itemCode(), "PHOTO", variant);
            }
            for (int i = 0; i < rule.minVideos(); i++) {
                variant = uploadEvidence(tech, jobId, item.itemCode(), "VIDEO", variant);
            }
        }
        technician.saveAssessment(tech, jobId, item.itemCode(),
                new AssessmentRequest(null, (long) revision, result, null, null, null, null,
                        null, null, measurements), null);
        return variant;
    }

    private int uploadEvidence(CurrentUser tech, String jobId, String itemCode, String type,
                               int variant) {
        byte[] content = type.equals("PHOTO") ? photoJpeg(variant) : videoMp4(variant);
        String mime = type.equals("PHOTO") ? "image/jpeg" : "video/mp4";
        String capturedAt = LocalDateTime.now(ZoneOffset.UTC).toString();
        EvidenceInitRequest request = new EvidenceInitRequest(type, mime,
                (long) content.length, sha256(content), capturedAt, "CAMERA", "demo-device",
                type.equals("PHOTO") ? 640 : null, type.equals("PHOTO") ? 480 : null,
                type.equals("VIDEO") ? 6000L : null, null, null, null);
        var evidence = technician.initEvidence(tech, jobId, itemCode, request);
        technician.uploadEvidence(tech, jobId, itemCode, evidence.id(), content);
        technician.completeEvidence(tech, jobId, itemCode, evidence.id(),
                new EvidenceCompleteRequest("Demo evidence", null, null));
        return variant + 1;
    }

    private static BigDecimal midway(BigDecimal min, BigDecimal max) {
        return min.add(max).divide(BigDecimal.valueOf(2), 3, RoundingMode.HALF_UP);
    }

    private static byte[] photoJpeg(int variant) {
        try {
            BufferedImage image = new BufferedImage(640, 480, BufferedImage.TYPE_INT_RGB);
            Graphics2D graphics = image.createGraphics();
            graphics.setColor(new Color(40 + (variant * 37) % 180, 110 + variant % 90,
                    190 - (variant * 23) % 150));
            graphics.fillRect(0, 0, 640, 480);
            graphics.setColor(Color.WHITE);
            graphics.drawString("TrueReport demo #" + variant, 24, 48);
            graphics.dispose();
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            ImageIO.write(image, "jpg", output);
            return output.toByteArray();
        } catch (java.io.IOException exception) {
            throw new IllegalStateException("Cannot render demo photo", exception);
        }
    }

    /** Minimal MP4-branded bytes: the evidence inspector verifies the ftyp magic. */
    private static byte[] videoMp4(int variant) {
        byte[] bytes = new byte[64];
        bytes[3] = 0x18;
        byte[] brand = "ftypmp42".getBytes(StandardCharsets.US_ASCII);
        System.arraycopy(brand, 0, bytes, 4, brand.length);
        bytes[32] = (byte) variant;
        bytes[33] = (byte) (variant >> 8);
        return bytes;
    }

    private static byte[] signaturePng() {
        try {
            BufferedImage image = new BufferedImage(240, 80, BufferedImage.TYPE_INT_RGB);
            Graphics2D graphics = image.createGraphics();
            graphics.setColor(Color.WHITE);
            graphics.fillRect(0, 0, 240, 80);
            graphics.setColor(Color.BLACK);
            graphics.drawString("Demo signature", 24, 44);
            graphics.dispose();
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            ImageIO.write(image, "png", output);
            return output.toByteArray();
        } catch (java.io.IOException exception) {
            throw new IllegalStateException("Cannot render demo signature", exception);
        }
    }

    private static String sha256(byte[] content) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(content));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }

    private int count(String table, UUID branchId) {
        String sql = table.equals("platform_jobs")
                ? "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id = ?"
                : "SELECT COUNT(*) FROM " + table
                        + " WHERE job_id IN (SELECT id FROM platform_jobs WHERE workshop_id = ?)";
        Integer value = jdbc.queryForObject(sql, Integer.class, branchId.toString());
        return value == null ? 0 : value;
    }
}
