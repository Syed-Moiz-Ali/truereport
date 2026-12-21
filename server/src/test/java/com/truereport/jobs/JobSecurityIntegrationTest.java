package com.truereport.jobs;

import com.truereport.reports.CleanPublicReportReader;
import com.truereport.reports.ReportService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import com.truereport.technician.TechnicianInspectionService;
import com.truereport.technician.TechnicianStore;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import java.util.UUID;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@TestPropertySource(
        properties = {
            "DB_USER=truereport",
            "PUBLIC_BASE_URL=http://localhost:8090",
            "SPRING_PROFILES_ACTIVE=dev",
            "SMTP_PORT=1026",
            "DELIVERY_EMAIL_PROVIDER=smtp",
            "DELIVERY_FAKE_ENABLED=false",
            "DELIVERY_ALLOWED_EMAIL_RECIPIENTS=qa.smtp@truereport.test",
            "truereport.delivery.worker-enabled=false"
        })
@Transactional
class JobSecurityIntegrationTest {
    @Autowired JdbcTemplate jdbc;
    @Autowired tools.jackson.databind.json.JsonMapper httpMapper;
    @Autowired PiiCipher pii;
    @Autowired PlatformJobStore jobs;
    @Autowired TechnicianStore evidence;
    @Autowired TechnicianInspectionService inspections;
    @Autowired WorkshopJobAdminService admin;
    @Autowired JobNotificationInbox notificationInbox;
    @Autowired ReportService reports;
    @Autowired CleanPublicReportReader reader;
    @Autowired PlatformJobTokenService tokens;
    CurrentUser technician;
    CurrentUser workshopAdmin;
    String jobId;
    String itemId;
    @Autowired com.truereport.shared.storage.ObjectStorage storage;
    @Autowired PlatformJobDocumentService documents;
    @Autowired CleanEvidencePublicationService publicEvidence;
    @Autowired io.micrometer.core.instrument.MeterRegistry meters;

    @BeforeEach
    void fixture() {
        UUID workshop = UUID.randomUUID();
        technician = new CurrentUser(UUID.randomUUID(), "tech@test", "TECHNICIAN", workshop, null);
        workshopAdmin =
                new CurrentUser(UUID.randomUUID(), "admin@test", "WORKSHOP_ADMIN", workshop, null);
        String template =
                jdbc.queryForObject(
                        "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        itemId = jdbc.queryForObject("SELECT id FROM platform_item_versions LIMIT 1", String.class);
        jobId = UUID.randomUUID().toString();
        jdbc.update(
                """
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_phone,
                 vehicle_vin, vehicle_make, vehicle_model, vehicle_year, vehicle_plate,
                 odometer_value, odometer_unit, transmission, fuel_type, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'IN_PROGRESS', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                jobId,
                workshop.toString(),
                "SEC-" + jobId.substring(0, 8),
                template,
                technician.userId().toString(),
                pii.encrypt("Owner"),
                pii.encrypt("+971500000099"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                workshopAdmin.userId().toString());
    }

    String asset(String status) {
        String id = UUID.randomUUID().toString();
        jdbc.update(
                """
                INSERT INTO platform_evidence_assets
                (id, job_id, item_version_id, item_code, type, status, mime, bytes, sha256,
                 captured_at, capture_source, quality_status, created_at, updated_at)
                VALUES (?, ?, ?, 'TEST', 'PHOTO', ?, 'image/jpeg', 1, ?, UTC_TIMESTAMP(6),
                        'CAMERA', 'PENDING', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
                """,
                id,
                jobId,
                itemId,
                status,
                "a".repeat(64));
        return id;
    }

    String version() {
        return jobs.insertReportVersion(
                jobId, 1, "{}", tokens.hash("{}"), workshopAdmin.userId().toString());
    }

    @Test
    void notificationInboxScopesReadsAndAcknowledgementToRecipientAndWorkshop() {
        String own = jobs.insertNotification(technician.workshopId().toString(),
                technician.userId().toString(), "JOB_REJECTED", "{}");
        String other = jobs.insertNotification(workshopAdmin.workshopId().toString(),
                workshopAdmin.userId().toString(), "JOB_PUBLISHED", "{}");
        assertEquals(List.of(own), notificationInbox.list(technician, false).stream()
                .map(com.truereport.jobs.api.WorkshopJobDtos.NotificationDto::id).toList());
        assertThrows(ApiException.class, () -> notificationInbox.read(technician, other));
        var foreign = new CurrentUser(technician.userId(), "tech@test", "TECHNICIAN",
                UUID.randomUUID(), null);
        assertThrows(ApiException.class, () -> notificationInbox.read(foreign, own));
        assertTrue(notificationInbox.read(technician, own).readAt().endsWith("Z"));
        assertTrue(notificationInbox.list(technician, true).isEmpty());
        assertEquals(1, notificationInbox.list(workshopAdmin, true).size());
    }

    String link(String version, String token) {
        return jobs.insertLink(jobId, version, tokens.hash(token), tokens.encrypt(token), true);
    }

    @Autowired com.truereport.identity.StaffService staff;
    @Autowired com.truereport.identity.UserRepository users;
    @Autowired com.truereport.tenancy.WorkshopRepository workshops;
    @Autowired com.truereport.tenancy.OrganisationRepository organisations;
    @Autowired com.truereport.tenancy.WorkshopMembershipRepository memberships;
    @Autowired com.truereport.identity.RefreshTokenRepository sessions;
    @Autowired com.truereport.shared.security.JwtService jwt;
    @Autowired com.truereport.shared.security.CurrentUserService currentUsers;

    @Test
    void disablingTechnicianReleasesOpenWorkAndImmediatelyDeniesExistingAccess() {
        var organisation = organisations.saveAndFlush(new com.truereport.tenancy.Organisation(
                "Staff safety test",
                "staff-safety-test-" + UUID.randomUUID().toString().substring(0, 8)));
        var workshopToSave = new com.truereport.tenancy.Workshop("Staff safety test");
        workshopToSave.setOrganisationId(organisation.getId());
        var workshop = workshops.saveAndFlush(workshopToSave);
        var user =
                users.saveAndFlush(
                        new com.truereport.identity.User(
                                UUID.randomUUID() + "@test.invalid", "test-hash", "Staff safety"));
        var membership =
                memberships.saveAndFlush(
                        new com.truereport.tenancy.WorkshopMembership(
                                workshop.getId(),
                                user.getId(),
                                com.truereport.tenancy.WorkshopRole.TECHNICIAN,
                                true));
        var now = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC);
        var session =
                sessions.saveAndFlush(
                        new com.truereport.identity.RefreshToken(
                                user.getId(),
                                UUID.randomUUID(),
                                new byte[32],
                                now,
                                now.plusDays(1)));
        var authentication =
                new org.springframework.security.oauth2.server.resource.authentication
                        .JwtAuthenticationToken(
                        jwt.decode(
                                jwt.issueAccess(
                                        user.getId(),
                                        user.getEmail(),
                                        "TECHNICIAN",
                                        workshop.getId(),
                                        session.getId())));
        var caller =
                new CurrentUser(
                        workshopAdmin.userId(),
                        "admin@test",
                        "WORKSHOP_ADMIN",
                        workshop.getId(),
                        null);
        jdbc.update(
                "UPDATE platform_jobs SET workshop_id=?,assigned_technician_id=? WHERE id=?",
                workshop.getId().toString(),
                user.getId().toString(),
                jobId);
        assertEquals(user.getId(), currentUsers.require(authentication).userId());
        var outsider =
                new CurrentUser(
                        caller.userId(), "admin@test", "WORKSHOP_ADMIN", UUID.randomUUID(), null);
        assertThrows(
                ApiException.class,
                () -> staff.setTechnicianEnabled(outsider, user.getId(), false, "Off duty"));
        assertEquals(
                "DISABLED",
                staff.setTechnicianEnabled(caller, user.getId(), false, "Off duty").status());
        assertNull(
                jobs.findJob(workshop.getId().toString(), jobId)
                        .orElseThrow()
                        .assignedTechnicianId());
        assertEquals(
                "AUTH_SESSION_INACTIVE",
                assertThrows(ApiException.class, () -> currentUsers.require(authentication))
                        .code());
        staff.setTechnicianEnabled(caller, user.getId(), true, "Returned");
        assertNull(
                jobs.findJob(workshop.getId().toString(), jobId)
                        .orElseThrow()
                        .assignedTechnicianId());
        jdbc.update(
                "UPDATE platform_jobs SET status='PENDING_REVIEW',assigned_technician_id=? WHERE id=?",
                user.getId().toString(),
                jobId);
        staff.setTechnicianEnabled(caller, user.getId(), false, "Off duty");
        assertEquals(
                user.getId().toString(),
                jobs.findJob(workshop.getId().toString(), jobId)
                        .orElseThrow()
                        .assignedTechnicianId());
    }

    @Test
    void signatureRetryReplaysAfterSubmissionWithoutChangingRecordedTime() {
        prepareSubmission();
        var stored = jobs.reportSignature(jobId).orElseThrow();
        var request =
                new com.truereport.technician.api.TechnicianDtos.SignatureRequest(
                        "Customer Owner",
                        "test-device",
                        "DRAWN",
                        java.util.Base64.getEncoder()
                                .encodeToString(storage.get(stored.storageKey())),
                        "image/png");
        var first = inspections.signature(technician, jobId, request, "signature-retry");
        jdbc.update("UPDATE platform_jobs SET status='PENDING_REVIEW' WHERE id=?", jobId);
        assertEquals(first, inspections.signature(technician, jobId, request, "signature-retry"));
        assertEquals(
                "JOB_NOT_EDITABLE",
                assertThrows(
                                ApiException.class,
                                () ->
                                        inspections.signature(
                                                technician, jobId, request, "new-signature"))
                        .code());
    }

    @Test
    void submissionHistoryIsTenantScopedImmutableAndIntegrityChecked() {
        String snapshot =
                "{\"score\":{\"score\":82,\"grade\":\"B\"},\"findings\":[{\"itemCode\":\"BRAKES\",\"resultCode\":\"PASS\",\"score\":90,\"notesEn\":\"Original finding\",\"notesAr\":\"ملاحظة الفحص\",\"issueValues\":[],\"measurements\":[]}]}";
        evidence.insertSubmission(
                jobId, snapshot, tokens.hash(snapshot), technician.userId().toString());
        var revisions = admin.submissions(workshopAdmin, jobId);
        assertEquals(1, revisions.size());
        assertEquals("Original finding", revisions.getFirst().findings().getFirst().notesEn());
        assertEquals(82, ((java.util.Map<?, ?>) revisions.getFirst().score()).get("score"));
        var httpJson = httpMapper.writeValueAsString(revisions);
        try {
            var wire = new com.fasterxml.jackson.databind.ObjectMapper().readTree(httpJson);
            assertTrue(wire.get(0).path("findings").get(0).path("issueValues").isArray());
            assertTrue(wire.get(0).path("findings").get(0).path("measurements").isArray());
            assertEquals(82, wire.get(0).path("score").path("score").asInt());
            assertEquals("ملاحظة الفحص", wire.get(0).path("findings").get(0).path("notesAr").asText());
        } catch (com.fasterxml.jackson.core.JsonProcessingException exception) {
            throw new AssertionError(exception);
        }
        assertThrows(
                ApiException.class,
                () ->
                        admin.submissions(
                                new CurrentUser(
                                        workshopAdmin.userId(),
                                        "admin@test",
                                        "WORKSHOP_ADMIN",
                                        UUID.randomUUID(),
                                        null),
                                jobId));
        jdbc.update("UPDATE platform_job_submissions SET snapshot_json='{}' WHERE job_id=?", jobId);
        assertEquals(
                "SUBMISSION_INTEGRITY_FAILED",
                assertThrows(ApiException.class, () -> admin.submissions(workshopAdmin, jobId))
                        .code());
    }

    @Autowired com.truereport.shared.audit.FieldAuditService fieldAudit;

    @Test
    void jobAuditPiiIsEncryptedAndLegacyBackfillPreservesValues() throws Exception {
        var mapper = new com.fasterxml.jackson.databind.ObjectMapper();
        String id = UUID.randomUUID().toString();
        jdbc.update(
                "INSERT INTO platform_audit_events(id,actor_role,action_code,entity_type,entity_id,before_json,occurred_at) VALUES (?,'WORKSHOP_ADMIN','JOB_UPDATED','JOB',?,?,UTC_TIMESTAMP(6))",
                id,
                jobId,
                "{\"customerName\":\"Legacy owner\",\"vehicleVin\":\"9BWZZZ377VT123456\",\"version\":3}");
        fieldAudit.backfillJobPii();
        String protectedJson =
                jdbc.queryForObject(
                        "SELECT before_json FROM platform_audit_events WHERE id=?",
                        String.class,
                        id);
        var audit = mapper.readTree(protectedJson);
        assertFalse(protectedJson.contains("Legacy owner"));
        assertFalse(audit.has("customerName"));
        assertEquals("Legacy owner", pii.decrypt(audit.path("customerNameEncrypted").asText()));
        assertEquals("9BWZZZ377VT123456", pii.decrypt(audit.path("vehicleVinEncrypted").asText()));
        assertEquals(3, audit.path("version").asInt());
        fieldAudit.backfillJobPii();
        assertEquals(
                protectedJson,
                jdbc.queryForObject(
                        "SELECT before_json FROM platform_audit_events WHERE id=?",
                        String.class,
                        id));
        fieldAudit.record(
                workshopAdmin,
                "JOB_UPDATED",
                "JOB",
                jobId,
                java.util.Map.of("customerName", "Current owner"),
                null,
                null,
                null);
        assertEquals(
                0,
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_audit_events WHERE entity_id=? AND before_json LIKE '%Current owner%'",
                        Integer.class, jobId));
    }

    @Test
    void retiredMasterItemsBlockNewJobsWithoutInvalidatingPinnedWork() {
        var before = inspections.checklist(technician, jobId);
        var pinned = evidence.checklist(jobId).orElseThrow().snapshotJson();
        String template =
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId)
                        .orElseThrow()
                        .templateVersionId();
        String master =
                jdbc.queryForObject(
                        "SELECT v.item_id FROM platform_template_items ti JOIN platform_item_versions v ON v.id=ti.item_version_id WHERE ti.template_version_id=? AND ti.included=TRUE LIMIT 1",
                        String.class,
                        template);
        jdbc.update("UPDATE platform_items SET status='RETIRED' WHERE id=?", master);
        var request =
                new com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest(
                        template,
                        "QA Owner",
                        "+971500000100",
                        null,
                        "9BWZZZ377VT654321",
                        "Toyota",
                        "Yaris",
                        2022,
                        "QA-RETIRE",
                        100,
                        "KM",
                        "AUTOMATIC",
                        "PETROL",
                        "en",
                        null,
                        null,
                        false);
        assertEquals(
                "TEMPLATE_CONTAINS_RETIRED_ITEMS",
                assertThrows(ApiException.class, () -> admin.create(workshopAdmin, request, null))
                        .code());
        assertEquals(
                before.items().size(), inspections.checklist(technician, jobId).items().size());
        assertEquals(pinned, evidence.checklist(jobId).orElseThrow().snapshotJson());
    }

    @Autowired com.truereport.delivery.DeliveryService deliveryService;
    @Autowired com.truereport.delivery.DeliveryRequestRepository deliveryRequests;
    @Autowired com.truereport.delivery.DeliveryAttemptRepository deliveryAttempts;

    @Test
    void queuedDeliveryCannotSendAfterConsentIsLostEvenIfLinkWasNotRevoked() {
        String version = version();
        String link = link(version, "queued-delivery");
        jdbc.update(
                "UPDATE platform_jobs SET status='PUBLISHED',review_status='APPROVED',publication_status='PUBLISHED',consent_granted=FALSE WHERE id=?",
                jobId);
        var request =
                new com.truereport.delivery.DeliveryRequestEntity(
                        workshopAdmin.workshopId(),
                        jobId,
                        version,
                        "EMAIL",
                        "q***@test.invalid",
                        new byte[32],
                        "en",
                        new byte[32],
                        new byte[32],
                        "PUBLIC_LINK",
                        workshopAdmin.userId(),
                        3);
        request.setPublicShareLinkId(link);
        request = deliveryRequests.saveAndFlush(request);
        deliveryService.deliver(request.getId());
        assertEquals("REPORT_NOT_FOUND", request.getLastErrorCode());
        assertNotEquals("SENT", request.getStatus());
        assertEquals(0, deliveryAttempts.countByDeliveryRequestId(request.getId()));
    }

    @Autowired org.springframework.mail.javamail.JavaMailSender mailSender;

    @Test
    @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(
            named = "RUN_SMTP_DELIVERY_TEST",
            matches = "true")
    void realSmtpFailureBudgetManualRetryAndPdfAttachmentReachLocalReceiver() throws Exception {
        jdbc.update(
                "UPDATE platform_jobs SET customer_email=? WHERE id=?",
                pii.encrypt("qa.smtp@truereport.test"),
                jobId);
        prepareSubmission();
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                null);
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        admin.approve(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                        null, null, row.version()),
                null);
        admin.updateConsent(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.JobConsentRequest(
                        true, "Local SMTP QA"));
        admin.publish(workshopAdmin, jobId, null, null);
        var queued =
                deliveryService.request(
                        workshopAdmin,
                        UUID.fromString(jobId),
                        new com.truereport.delivery.api.SendDeliveryRequest("EMAIL", "en"),
                        "smtp-qa");
        assertEquals(
                queued.id(),
                deliveryService
                        .request(
                                workshopAdmin,
                                UUID.fromString(jobId),
                                new com.truereport.delivery.api.SendDeliveryRequest("EMAIL", "en"),
                                "smtp-qa")
                        .id());
        var sender = (org.springframework.mail.javamail.JavaMailSenderImpl) mailSender;
        int originalPort = sender.getPort();
        int unavailablePort;
        try (var socket = new java.net.ServerSocket(0)) {
            unavailablePort = socket.getLocalPort();
        }
        try {
            sender.setPort(unavailablePort);
            var request = deliveryRequests.findById(queued.id()).orElseThrow();
            deliveryService.deliver(queued.id());
            assertTrue(
                    request.getNextAttemptAt()
                            .isAfter(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)));
            deliveryService.deliver(queued.id());
            assertEquals(
                    1, request.getAttempts(), "A second worker must honor the current retry delay");
            for (int attempt = 1; attempt < 3; attempt++) {
                // Make the test request due instead of sleeping through exponential backoff.
                org.springframework.test.util.ReflectionTestUtils.setField(
                        request,
                        "nextAttemptAt",
                        java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).minusSeconds(1));
                deliveryService.deliver(queued.id());
            }
            assertEquals("DEAD_LETTER", request.getStatus());
            assertEquals("SMTP_FAILED", request.getLastErrorCode());
            deliveryService.retry(workshopAdmin, UUID.fromString(jobId), queued.id(), "smtp-retry");
            deliveryService.deliver(queued.id());
            assertEquals(
                    "RETRY_PENDING",
                    request.getStatus(),
                    "Manual retry grants a fresh attempt budget");
            sender.setPort(originalPort);
            org.springframework.test.util.ReflectionTestUtils.setField(
                    request,
                    "nextAttemptAt",
                    java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).minusSeconds(1));
            deliveryService.deliver(queued.id());
            assertEquals("SENT", request.getStatus());
            assertTrue(request.isPdfAttached());
            assertEquals(5, deliveryAttempts.countByDeliveryRequestId(queued.id()));
            assertEquals(
                    "smtp",
                    deliveryAttempts
                            .findByDeliveryRequestIdOrderByAttemptNoAsc(queued.id())
                            .getLast()
                            .getProvider());
            deliveryService.deliver(queued.id());
            assertEquals(5, deliveryAttempts.countByDeliveryRequestId(queued.id()));
            var http = java.net.http.HttpClient.newHttpClient();
            var messages =
                    http.send(
                            java.net.http.HttpRequest.newBuilder(
                                            java.net.URI.create(
                                                    "http://127.0.0.1:8026/api/v1/messages"))
                                    .GET()
                                    .build(),
                            java.net.http.HttpResponse.BodyHandlers.ofString());
            assertEquals(200, messages.statusCode());
            var json = new com.fasterxml.jackson.databind.ObjectMapper().readTree(messages.body());
            String messageId = null;
            for (var message : json.path("messages"))
                if (message.path("Snippet").asText().contains(row.reference()))
                    messageId = message.path("ID").asText();
            assertNotNull(
                    messageId, "The local receiver must contain this report's actual SMTP message");
            var raw =
                    http.send(
                            java.net.http.HttpRequest.newBuilder(
                                            java.net.URI.create(
                                                    "http://127.0.0.1:8026/api/v1/message/"
                                                            + messageId
                                                            + "/raw"))
                                    .GET()
                                    .build(),
                            java.net.http.HttpResponse.BodyHandlers.ofByteArray());
            assertEquals(200, raw.statusCode());
            var mime =
                    new jakarta.mail.internet.MimeMessage(
                            jakarta.mail.Session.getInstance(new java.util.Properties()),
                            new java.io.ByteArrayInputStream(raw.body()));
            var multipart = (jakarta.mail.Multipart) mime.getContent();
            boolean foundPdf = false;
            for (int part = 0; part < multipart.getCount(); part++) {
                var body = multipart.getBodyPart(part);
                if ("inspection-report.pdf".equals(body.getFileName())) {
                    byte[] bytes = body.getInputStream().readAllBytes();
                    assertTrue(
                            new String(bytes, 0, 5, java.nio.charset.StandardCharsets.US_ASCII)
                                    .startsWith("%PDF-"));
                    foundPdf = true;
                }
            }
            assertTrue(foundPdf, "Actual SMTP MIME must contain the generated PDF");
        } finally {
            sender.setPort(originalPort);
        }
    }

    @Test
    void publishedJobListUsesBoundedQueriesAndExposesConsentWithdrawal() {
        for (int index = 0; index < 19; index++) {
            String id = UUID.randomUUID().toString();
            jdbc.update(
                    """
                    INSERT INTO platform_jobs(id,workshop_id,reference,status,review_status,publication_status,template_version_id,
                      assigned_technician_id,customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,
                      odometer_value,odometer_unit,transmission,fuel_type,created_by,created_at,updated_at,organisation_id)
                    SELECT ?,workshop_id,?,'PUBLISHED','APPROVED','PUBLISHED',template_version_id,
                      assigned_technician_id,customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,
                      odometer_value,odometer_unit,transmission,fuel_type,created_by,created_at,updated_at,organisation_id FROM platform_jobs WHERE id=?
                    """,
                    id,
                    "BATCH-" + id.substring(0, 8),
                    jobId);
        }
        jdbc.update(
                "UPDATE platform_jobs SET status='PUBLISHED',review_status='APPROVED',publication_status='PUBLISHED',consent_granted=TRUE WHERE workshop_id=?",
                workshopAdmin.workshopId().toString());
        var ids =
                jdbc.queryForList(
                        "SELECT id FROM platform_jobs WHERE workshop_id=?",
                        String.class,
                        workshopAdmin.workshopId().toString());
        for (String id : ids) {
            String version =
                    jobs.insertReportVersion(
                            id, 1, "{}", tokens.hash("{}"), workshopAdmin.userId().toString());
            jobs.insertLink(id, version, tokens.hash(id), tokens.encrypt(id), true);
        }
        jobs.backfillPrivateSearch();
        admin.listJobs(workshopAdmin, 0, 1, null, null, null, null);
        long before =
                jdbc.queryForObject(
                        "SHOW SESSION STATUS LIKE 'Questions'", (rs, n) -> rs.getLong("Value"));
        admin.listJobs(workshopAdmin, 0, 1, null, null, null, null);
        long small =
                jdbc.queryForObject(
                                "SHOW SESSION STATUS LIKE 'Questions'",
                                (rs, n) -> rs.getLong("Value"))
                        - before;
        before =
                jdbc.queryForObject(
                        "SHOW SESSION STATUS LIKE 'Questions'", (rs, n) -> rs.getLong("Value"));
        var page = admin.listJobs(workshopAdmin, 0, 20, null, null, null, null);
        long large =
                jdbc.queryForObject(
                                "SHOW SESSION STATUS LIKE 'Questions'",
                                (rs, n) -> rs.getLong("Value"))
                        - before;
        assertEquals(20, page.items().size());
        assertTrue(
                large <= small + 2,
                "Queries must stay bounded: one row=" + small + ", twenty rows=" + large);
        assertTrue(
                page.items().stream()
                        .allMatch(job ->
                                job.allowedActions().stream()
                                        .anyMatch(action -> "CONSENT".equals(action.code()))));
        assertTrue(
                page.items().stream()
                        .allMatch(job ->
                                job.allowedActions().stream()
                                        .anyMatch(action -> "REVOKE".equals(action.code()))));
        System.out.println(
                "Published job list SQL questions: one row=" + small + ", twenty rows=" + large);
    }

    @Test
    void uploadedEvidenceDoesNotCountAndDedupeIsJobScoped() {
        String id = asset("UPLOADED");
        assertEquals(0, evidence.evidenceCount(jobId, "TEST", "PHOTO"));
        assertTrue(evidence.duplicateSha(jobId, "a".repeat(64)));
        assertFalse(evidence.duplicateSha(UUID.randomUUID().toString(), "a".repeat(64)));
        jdbc.update("UPDATE platform_evidence_assets SET status='VERIFIED' WHERE id=?", id);
        assertEquals(1, evidence.evidenceCount(jobId, "TEST", "PHOTO"));
    }

    @Test
    void allEvidenceMutationsRejectSubmittedAndTerminalJobs() {
        String id = asset("UPLOADED");
        for (String state :
                new String[] {
                    "PENDING_REVIEW", "APPROVED", "PUBLISHED", "REJECTED", "CANCELLED", "CLOSED"
                }) {
            jdbc.update("UPDATE platform_jobs SET status=? WHERE id=?", state, jobId);
            assertEquals(
                    "JOB_NOT_EDITABLE",
                    assertThrows(
                                    ApiException.class,
                                    () ->
                                            inspections.uploadEvidence(
                                                    technician, jobId, "TEST", id, new byte[0]))
                            .code());
            assertEquals(
                    "JOB_NOT_EDITABLE",
                    assertThrows(
                                    ApiException.class,
                                    () ->
                                            inspections.completeEvidence(
                                                    technician, jobId, "TEST", id, null))
                            .code());
            assertEquals(
                    "JOB_NOT_EDITABLE",
                    assertThrows(
                                    ApiException.class,
                                    () -> inspections.deleteEvidence(technician, jobId, "TEST", id))
                            .code());
        }
        assertEquals(
                "UPLOADED",
                jdbc.queryForObject(
                        "SELECT status FROM platform_evidence_assets WHERE id=?",
                        String.class,
                        id));
    }

    @Test
    void evidenceMutationHidesJobsFromOtherTenantsAndTechnicians() {
        String id = asset("UPLOADED");
        for (CurrentUser intruder :
                new CurrentUser[] {
                    new CurrentUser(
                            technician.userId(), "x@test", "TECHNICIAN", UUID.randomUUID(), null),
                    new CurrentUser(
                            UUID.randomUUID(),
                            "x@test",
                            "TECHNICIAN",
                            technician.workshopId(),
                            null)
                }) {
            assertEquals(
                    "JOB_NOT_FOUND",
                    assertThrows(
                                    ApiException.class,
                                    () -> inspections.deleteEvidence(intruder, jobId, "TEST", id))
                            .code());
        }
    }

    @Test
    void reportActivationCannotBypassApprovalEvenWithConsentAndReport() {
        version();
        jdbc.update("UPDATE platform_jobs SET consent_granted=TRUE WHERE id=?", jobId);
        assertEquals(
                "JOB_NOT_APPROVED",
                assertThrows(
                                ApiException.class,
                                () -> reports.activate(workshopAdmin, UUID.fromString(jobId)))
                        .code());
        assertEquals(
                0,
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_public_links WHERE job_id=?",
                        Integer.class,
                        jobId));
    }

    @Test
    void databaseRejectsSecondActiveLink() {
        String v = version();
        link(v, "first");
        assertThrows(DataIntegrityViolationException.class, () -> link(v, "second"));
    }

    @Test
    void bypassLinkCanBeRevokedAndPublicationTimeIsCleared() {
        String v = version();
        link(v, "bypass");
        jdbc.update(
                "UPDATE platform_jobs SET status='APPROVED', review_status='APPROVED', published_at=UTC_TIMESTAMP(6) WHERE id=?",
                jobId);
        admin.revoke(workshopAdmin, jobId, "PRIVACY");
        assertEquals("REVOKED", jobs.latestLink(jobId).orElseThrow().status());
        assertEquals(
                "APPROVED",
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow().status());
        assertNull(
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId)
                        .orElseThrow()
                        .publishedAt());
        assertEquals("REVOKED", reader.findByToken("bypass").orElseThrow().status());
    }

    @Test
    void expiredOrInconsistentPublicationCannotExposeReport() {
        String v = version();
        String id = link(v, "expiry");
        assertEquals("REVOKED", reader.findByToken("expiry").orElseThrow().status());
        jdbc.update(
                "UPDATE platform_jobs SET status='PUBLISHED', publication_status='PUBLISHED', review_status='APPROVED', consent_granted=TRUE WHERE id=?",
                jobId);
        assertEquals("ACTIVE", reader.findByToken("expiry").orElseThrow().status());
        jdbc.update(
                "UPDATE platform_public_links SET expires_at=DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 1 SECOND) WHERE id=?",
                id);
        assertEquals("REVOKED", reader.findByToken("expiry").orElseThrow().status());
        assertTrue(jobs.activeLink(jobId).isEmpty());
    }

    void prepareSubmission() {
        var checklist = inspections.checklist(technician, jobId);
        for (var item : checklist.items()) {
            evidence.insertAssessment(
                    jobId,
                    item.itemVersionId(),
                    item.itemCode(),
                    "NO_ISSUE_OBSERVED",
                    null,
                    "NO_ISSUE_OBSERVED",
                    100,
                    100,
                    null,
                    null,
                    null,
                    null,
                    1L,
                    technician.userId().toString());
            int photos = 1, videos = 1;
            for (var rule : item.evidenceRules()) {
                if ("NO_ISSUE_OBSERVED".equals(rule.resultCode())) {
                    photos = Math.max(photos, rule.minPhotos());
                    videos = Math.max(videos, rule.minVideos());
                }
            }
            for (String type : new String[] {"PHOTO", "VIDEO", "DOCUMENT"}) {
                int count = type.equals("PHOTO") ? photos : type.equals("VIDEO") ? videos : 1;
                for (int i = 0; i < count; i++) {
                    String id = UUID.randomUUID().toString();
                    byte[] content;
                    if (type.equals("PHOTO")) {
                        try {
                            var image =
                                    new java.awt.image.BufferedImage(
                                            640, 480, java.awt.image.BufferedImage.TYPE_INT_RGB);
                            var output = new java.io.ByteArrayOutputStream();
                            javax.imageio.ImageIO.write(image, "jpg", output);
                            content = output.toByteArray();
                        } catch (Exception exception) {
                            throw new IllegalStateException(exception);
                        }
                    } else {
                        content = new byte[] {1};
                    }
                    storage.put(
                            "test/" + id,
                            content,
                            type.equals("VIDEO") ? "video/mp4" : "image/jpeg");
                    evidence.insertEvidence(
                            id,
                            jobId,
                            item.itemVersionId(),
                            item.itemCode(),
                            null,
                            type,
                            "test/" + id,
                            type.equals("VIDEO") ? "video/mp4" : "image/jpeg",
                            content.length,
                            tokens.hash(id),
                            java.time.LocalDateTime.now(),
                            "CAMERA",
                            null,
                            640,
                            480,
                            6000L,
                            null,
                            null,
                            technician.userId().toString());
                    evidence.completeEvidence(id, null, null, null);
                }
            }
        }
        try {
            var image =
                    new java.awt.image.BufferedImage(
                            240, 80, java.awt.image.BufferedImage.TYPE_INT_RGB);
            var graphics = image.createGraphics();
            graphics.setColor(java.awt.Color.WHITE);
            graphics.fillRect(0, 0, 240, 80);
            graphics.setColor(java.awt.Color.BLACK);
            graphics.drawString("Customer signature", 20, 40);
            graphics.dispose();
            var output = new java.io.ByteArrayOutputStream();
            javax.imageio.ImageIO.write(image, "png", output);
            inspections.signature(
                    technician,
                    jobId,
                    new com.truereport.technician.api.TechnicianDtos.SignatureRequest(
                            "Customer Owner",
                            "test-device",
                            "DRAWN",
                            java.util.Base64.getEncoder().encodeToString(output.toByteArray()),
                            "image/png"));
        } catch (java.io.IOException exception) {
            throw new IllegalStateException(exception);
        }
    }

    @Test
    void submissionReworkResubmissionPreservesRevisionsAndApprovalUsesFrozenScore()
            throws Exception {
        prepareSubmission();
        var submitted =
                inspections.complete(
                        technician,
                        jobId,
                        new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                        null);
        assertEquals("PENDING_REVIEW", submitted.status());
        assertTrue(submitted.completedAt().endsWith("Z"));
        String first =
                jdbc.queryForObject(
                        "SELECT snapshot_json FROM platform_job_submissions WHERE job_id=? AND revision=1",
                        String.class,
                        jobId);
        var snapshot = new com.fasterxml.jackson.databind.ObjectMapper().readTree(first);
        assertFalse(snapshot.path("findings").isEmpty());
        assertFalse(snapshot.path("evidence").isEmpty());
        assertTrue(snapshot.hasNonNull("signature"));
        assertTrue(snapshot.has("categoryWeights"));
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        String reviewedItem =
                inspections.checklist(technician, jobId).items().getFirst().itemCode();
        admin.reject(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.RejectJobRequest(
                        "Correct findings",
                        row.version(),
                        java.util.List.of(
                                new com.truereport.jobs.api.WorkshopJobDtos.ItemReviewComment(
                                        reviewedItem, "Verify this measurement again"))));
        assertTrue(
                inspections.checklist(technician, jobId).reviewComments().stream()
                        .anyMatch(comment ->
                                comment.itemCode().equals(reviewedItem)
                                        && comment.comment()
                                                .equals("Verify this measurement again")));
        row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        assertNull(row.approvedAt());
        admin.reopen(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.RejectJobRequest(
                        "Rework authorized", row.version()));
        assertFalse(
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId)
                        .orElseThrow()
                        .signaturePresent());
        evidence.updateSignaturePresent(jobId);
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(2L),
                null);
        assertEquals(
                first,
                jdbc.queryForObject(
                        "SELECT snapshot_json FROM platform_job_submissions WHERE job_id=? AND revision=1",
                        String.class,
                        jobId));
        assertEquals(
                2,
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_job_submissions WHERE job_id=?",
                        Integer.class,
                        jobId));
        row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        Integer frozenScore = row.score();
        String frozenGrade = row.gradeCode();
        jdbc.update("UPDATE platform_grade_boundaries SET grade_code='ZZ'");
        assertEquals(frozenScore, admin.review(workshopAdmin, jobId).scorePreview());
        assertEquals(frozenGrade, admin.review(workshopAdmin, jobId).gradePreview());
        var approved =
                admin.approve(
                        workshopAdmin,
                        jobId,
                        new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                                null, null, row.version()),
                        null);
        assertEquals("APPROVED", approved.status());
        assertFalse(approved.consentGranted());
        assertEquals(frozenGrade, approved.gradeCode());
        assertEquals(frozenScore, approved.score());
    }

    @Test
    void cancellationClosesAssignmentsAndClearsTechnicianAndReviewState() {
        jobs.insertAssignment(
                jobId,
                technician.userId().toString(),
                workshopAdmin.userId().toString(),
                "Original assignment");
        jdbc.update(
                "UPDATE platform_jobs SET status='PENDING_REVIEW', review_status='PENDING_REVIEW' WHERE id=?",
                jobId);
        var cancelled =
                admin.cancel(
                        workshopAdmin,
                        jobId,
                        new com.truereport.jobs.api.WorkshopJobDtos.CancelJobRequest(
                                "Customer request", 0));
        assertNull(cancelled.assignedTechnicianId());
        assertEquals("NOT_SUBMITTED", cancelled.reviewStatus());
        assertEquals("Original assignment", jobs.assignments(jobId).getFirst().reason());
        assertNotNull(jobs.assignments(jobId).getFirst().unassignedAt());
    }

    @Test
    void encryptedPrivateSearchAndDuplicateVinUseScopedIndexes() {
        jobs.backfillPrivateSearch();
        for (String search :
                new String[] {"9bwzzz377vt123456", "TEST", "owner", "+971 50 000 0099"}) {
            assertEquals(
                    1,
                    jobs.countJobs(
                            workshopAdmin.workshopId().toString(), null, search, null, null));
            assertEquals(
                    jobId,
                    jobs.listJobs(
                                    workshopAdmin.workshopId().toString(),
                                    null,
                                    search,
                                    null,
                                    null,
                                    0,
                                    20)
                            .getFirst()
                            .id());
            assertEquals(0, jobs.countJobs(UUID.randomUUID().toString(), null, search, null, null));
        }
        String stored =
                jdbc.queryForObject(
                        "SELECT vehicle_vin FROM platform_jobs WHERE id=?", String.class, jobId);
        String index =
                jdbc.queryForObject(
                        "SELECT vin_search FROM platform_jobs WHERE id=?", String.class, jobId);
        assertNotEquals("9BWZZZ377VT123456", stored);
        assertTrue(index.matches("[0-9a-f]{64}"));
        assertNotEquals(
                pii.searchToken(UUID.randomUUID().toString(), "vin", "9BWZZZ377VT123456"), index);
        assertEquals(
                1,
                jobs.countOtherJobsWithVin(
                        workshopAdmin.workshopId().toString(), "9BWZZZ377VT123456", "other-job"));
        assertEquals(
                0,
                jobs.countOtherJobsWithVin(
                        workshopAdmin.workshopId().toString(), "9BWZZZ377VT123456", jobId));
        assertTrue(
                admin.listJobs(workshopAdmin, 0, 20, null, null, null, null)
                        .items()
                        .getFirst()
                        .warnings()
                        .isEmpty());
        String duplicate = UUID.randomUUID().toString();
        jdbc.update(
                """
                INSERT INTO platform_jobs (id,workshop_id,reference,status,review_status,publication_status,template_version_id,
                  customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,
                  odometer_value,odometer_unit,transmission,fuel_type,created_by,created_at,updated_at,organisation_id)
                SELECT ?,workshop_id,?,'DRAFT','NOT_SUBMITTED','UNPUBLISHED',template_version_id,
                  customer_name,customer_phone,vehicle_vin,vehicle_make,vehicle_model,vehicle_year,vehicle_plate,
                  odometer_value,odometer_unit,transmission,fuel_type,created_by,created_at,updated_at,organisation_id
                FROM platform_jobs WHERE id=?
                """,
                duplicate,
                "DUP-" + duplicate.substring(0, 8),
                jobId);
        jobs.backfillPrivateSearch();
        var page = admin.listJobs(workshopAdmin, 0, 20, null, null, null, null);
        assertEquals(2, page.items().size());
        assertTrue(page.items().stream().allMatch(job -> job.warnings().contains("DUPLICATE_VIN")));
        var from = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).minusDays(1);
        var customers = jobs.customerCounts(workshopAdmin.workshopId().toString(), from);
        assertEquals(1, customers.served());
        assertEquals(1, customers.repeat());
        assertEquals(
                2,
                jobs.topCustomers(workshopAdmin.workshopId().toString(), from).getFirst().jobs());
        assertEquals(
                "Owner",
                jobs.topCustomers(workshopAdmin.workshopId().toString(), from).getFirst().name());
        assertEquals(0, jobs.customerCounts(UUID.randomUUID().toString(), from).served());
        String identity =
                jdbc.queryForObject(
                        "SELECT customer_name_identity FROM platform_jobs WHERE id=?",
                        String.class,
                        jobId);
        assertTrue(identity.matches("[0-9a-f]{64}"));
        assertNotEquals(identity, pii.customerNameIdentity(UUID.randomUUID().toString(), "Owner"));

        assertTrue(
                jobs
                        .duplicateVinWarnings(
                                jobs.listJobs(
                                        workshopAdmin.workshopId().toString(),
                                        null,
                                        null,
                                        null,
                                        null,
                                        0,
                                        20),
                                UUID.randomUUID().toString())
                        .values()
                        .stream()
                        .allMatch(java.util.List::isEmpty));
    }

    @Test
    void turnaroundAggregateExcludesInvalidIntervalsAndOtherTenants() {
        var from = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).minusDays(1);
        assertEquals(
                0, jobs.turnaround(workshopAdmin.workshopId().toString(), from).completedJobs());
        jdbc.update(
                "UPDATE platform_jobs SET started_at=DATE_SUB(UTC_TIMESTAMP(),INTERVAL 121 MINUTE),completed_at=UTC_TIMESTAMP() WHERE id=?",
                jobId);
        var summary = jobs.turnaround(workshopAdmin.workshopId().toString(), from);
        assertEquals(1, summary.completedJobs());
        assertEquals(121L, summary.averageMinutes());
        assertEquals(0, jobs.turnaround(UUID.randomUUID().toString(), from).completedJobs());
        jdbc.update(
                "UPDATE platform_jobs SET completed_at=DATE_SUB(started_at,INTERVAL 1 MINUTE) WHERE id=?",
                jobId);
        assertNull(jobs.turnaround(workshopAdmin.workshopId().toString(), from).averageMinutes());
    }

    @Test
    void invitedAssignmentMustBeAcceptedBeforeInspectionChanges() {
        jobs.initializeAssignmentStatus(jobId, true);
        jobs.insertAssignment(
                jobId,
                technician.userId().toString(),
                workshopAdmin.userId().toString(),
                "Invitation");
        String id = asset("UPLOADED");
        assertEquals(
                "JOB_NOT_EDITABLE",
                assertThrows(
                                ApiException.class,
                                () -> inspections.deleteEvidence(technician, jobId, "TEST", id))
                        .code());
        var accepted =
                inspections.decideAssignment(
                        technician,
                        jobId,
                        new com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest(
                                0, null),
                        true);
        assertEquals("ACCEPTED", accepted.assignmentStatus());
        inspections.deleteEvidence(technician, jobId, "TEST", id);
        assertEquals(
                "DELETED",
                jdbc.queryForObject(
                        "SELECT status FROM platform_evidence_assets WHERE id=?",
                        String.class,
                        id));
        assertNotNull(
                jdbc.queryForObject(
                        "SELECT accepted_at FROM platform_job_assignments WHERE job_id=?",
                        java.sql.Timestamp.class,
                        jobId));
    }

    @Test
    void decliningRequiresReasonClosesInvitationAndRemovesAccess() {
        jobs.initializeAssignmentStatus(jobId, true);
        jobs.insertAssignment(
                jobId,
                technician.userId().toString(),
                workshopAdmin.userId().toString(),
                "Invitation");
        assertEquals(
                "DECLINE_REASON_REQUIRED",
                assertThrows(
                                ApiException.class,
                                () ->
                                        inspections.decideAssignment(
                                                technician,
                                                jobId,
                                                new com.truereport.technician.api.TechnicianDtos
                                                        .AssignmentDecisionRequest(0, ""),
                                                false))
                        .code());
        inspections.decideAssignment(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.AssignmentDecisionRequest(
                        0, "Unavailable"),
                false);
        assertNull(
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId)
                        .orElseThrow()
                        .assignedTechnicianId());
        assertEquals(
                "JOB_NOT_FOUND",
                assertThrows(ApiException.class, () -> inspections.job(technician, jobId)).code());
        assertEquals(
                "Unavailable",
                jdbc.queryForObject(
                        "SELECT decline_reason FROM platform_job_assignments WHERE job_id=?",
                        String.class,
                        jobId));
    }

    @org.junit.jupiter.api.AfterEach
    void cleanupObjects() {
        for (String key :
                jdbc.queryForList(
                        "SELECT storage_key FROM platform_job_signatures WHERE job_id=?",
                        String.class,
                        jobId)) {
            if (key != null)
                try {
                    storage.delete(key);
                } catch (RuntimeException ignored) {
                }
        }
        for (String column : new String[] {"storage_key", "normalized_key"}) {
            for (String key :
                    jdbc.queryForList(
                            "SELECT " + column + " FROM platform_evidence_assets WHERE job_id=?",
                            String.class,
                            jobId)) {
                if (key != null)
                    try {
                        storage.delete(key);
                    } catch (RuntimeException ignored) {
                    }
            }
        }
        for (String key :
                jdbc.queryForList(
                        "SELECT d.storage_key FROM platform_report_documents d JOIN platform_report_versions v ON v.id=d.report_version_id WHERE v.job_id=?",
                        String.class,
                        jobId)) {
            if (key != null)
                try {
                    storage.delete(key);
                } catch (RuntimeException ignored) {
                }
        }
    }

    @Test
    void approvedPublicationGeneratesRealDocumentsAndSupportsRevokeRepublishRotate()
            throws Exception {
        prepareSubmission();
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                null);
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        admin.approve(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                        null, null, row.version()),
                "approve-once");
        String approvedSnapshot =
                jdbc.queryForObject(
                        "SELECT snapshot_json FROM platform_report_versions WHERE job_id=?",
                        String.class,
                        jobId);
        assertTrue(approvedSnapshot.contains("data:image/png;base64,"));
        assertTrue(approvedSnapshot.contains("Customer Owner"));
        assertTrue(approvedSnapshot.contains("\"gradeBoundaries\""));
        assertEquals(
                "CONSENT_REQUIRED",
                assertThrows(
                                ApiException.class,
                                () -> admin.publish(workshopAdmin, jobId, null, "publish-once"))
                        .code());
        admin.updateConsent(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.JobConsentRequest(
                        true, "Customer granted consent"));
        var published = admin.publish(workshopAdmin, jobId, null, "publish-once");
        assertEquals("ACTIVE", published.status());
        assertTrue(notificationInbox.list(technician, false).stream()
                .anyMatch(event -> "JOB_PUBLISHED".equals(event.type())));
        assertEquals(
                published.token(),
                admin.publish(workshopAdmin, jobId, null, "publish-once").token());
        var docs = admin.documents(workshopAdmin, jobId);
        assertFalse(docs.isEmpty());
        assertTrue(docs.stream().allMatch(doc -> "READY".equals(doc.status())));
        assertEquals(1, docs.size(),
                "R1-01: one primary document per published version, not one per type");
        byte[] pdf = admin.documentContent(workshopAdmin, jobId, docs.getFirst().id()).bytes();
        assertTrue(
                new String(pdf, java.nio.charset.StandardCharsets.ISO_8859_1).startsWith("%PDF-"));
        java.nio.file.Files.write(java.nio.file.Path.of("target/remediation-report-en.pdf"), pdf);
        admin.revoke(workshopAdmin, jobId, "PRIVACY");
        assertEquals("REVOKED", reader.findByToken(published.token()).orElseThrow().status());
        var republished = admin.publish(workshopAdmin, jobId, null, "republish-once");
        assertNotEquals(published.token(), republished.token());
        var rotated = admin.rotateToken(workshopAdmin, jobId);
        assertTrue(reader.findByToken(republished.token()).isEmpty());
        assertEquals("ACTIVE", reader.findByToken(rotated.token()).orElseThrow().status());
        admin.unpublish(workshopAdmin, jobId, "Customer request");
        assertEquals("REVOKED", reader.findByToken(rotated.token()).orElseThrow().status());
        assertEquals(
                0,
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_public_links WHERE job_id=? AND status='ACTIVE'",
                        Integer.class,
                        jobId));
    }

    @Autowired com.truereport.shared.i18n.ContentTranslationStore translationStore;
    @Autowired com.truereport.shared.i18n.ContentTranslationService translationService;
    @Autowired com.truereport.shared.i18n.ContentSourceCatalog translationSources;
    @Autowired com.truereport.shared.i18n.TranslationReviewGate translationGate;

    @Test
    void translationsReviewedAfterApprovalCreateImmutableRenderRevisionAtPublication()
            throws Exception {
        jdbc.update("UPDATE platform_jobs SET preferred_language='ar' WHERE id=?", jobId);
        prepareSubmission();
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                null);
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        admin.approve(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                        null, null, row.version()),
                null);
        var original = jobs.latestReportVersion(jobId).orElseThrow();
        var reportItems = jobs.reportItems(jobId);
        var first = reportItems.getFirst();
        // Reviewed target-language fixture; only metadata/content for the transaction's test is
        // changed.
        String reviewedLabel = "اسم الفحص بعد المراجعة";
        translationStore.upsert(
                "ITEM",
                first.itemVersionId(),
                "label",
                "ar",
                reviewedLabel,
                "AUTHORED",
                "REVIEWED",
                "en",
                translationService.hash(first.labelEn()),
                null,
                workshopAdmin.userId().toString());
        var itemIds =
                reportItems.stream().map(PlatformJobStore.ReportItemRow::itemVersionId).toList();
        for (int batch = 0; batch < 10; batch++) {
            var issues = translationGate.languageIssuesFor("ITEM", itemIds, "ar");
            if (issues.isEmpty()) break;
            for (var issue : issues) {
                String source =
                        translationSources.source(
                                issue.entityType(), issue.entityId(), issue.field(), "en");
                translationStore.upsert(
                        issue.entityType(),
                        issue.entityId(),
                        issue.field(),
                        "ar",
                        "تعليمات فحص للاختبار",
                        "AUTHORED",
                        "REVIEWED",
                        "en",
                        translationService.hash(source),
                        null,
                        workshopAdmin.userId().toString());
            }
        }
        assertTrue(translationGate.languageIssuesFor("ITEM", itemIds, "ar").isEmpty());
        translationService.invalidateAll();
        admin.updateConsent(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.JobConsentRequest(
                        true, "QA publication consent"));
        admin.publish(workshopAdmin, jobId, null, null);
        var localized = jobs.latestReportVersion(jobId).orElseThrow();
        assertTrue(localized.versionNo() > original.versionNo());
        assertTrue(localized.snapshotJson().contains(reviewedLabel));
        assertEquals(
                original.snapshotJson(),
                jdbc.queryForObject(
                        "SELECT snapshot_json FROM platform_report_versions WHERE id=?",
                        String.class,
                        original.id()));
        var mapper = new com.fasterxml.jackson.databind.ObjectMapper();
        assertEquals(
                mapper.readTree(original.snapshotJson()).path("score"),
                mapper.readTree(localized.snapshotJson()).path("score"));
        assertEquals(
                mapper.readTree(original.snapshotJson()).path("signature"),
                mapper.readTree(localized.snapshotJson()).path("signature"));
    }

    @Test
    void arabicApprovedDocumentUsesRealRtlRendererWithoutPublishing() throws Exception {
        jdbc.update("UPDATE platform_jobs SET preferred_language='ar' WHERE id=?", jobId);
        prepareSubmission();
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                null);
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        admin.approve(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                        null, null, row.version()),
                null);
        row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        publicEvidence.prepare(jobId);
        documents.generateForVersion(row, jobs.latestReportVersion(jobId).orElseThrow().id());
        var generated = admin.documents(workshopAdmin, jobId);
        assertFalse(generated.isEmpty());
        assertTrue(
                generated.stream()
                        .allMatch(doc ->
                                "ar".equals(doc.language()) && "READY".equals(doc.status())));
        java.nio.file.Files.write(
                java.nio.file.Path.of("target/remediation-report-ar.pdf"),
                admin.documentContent(workshopAdmin, jobId, generated.getFirst().id()).bytes());
        assertTrue(jobs.activeLink(jobId).isEmpty());
    }

    /**
     * R0-01 + R1-01: document types define no distinct content, so N type rows
     * used to render the same snapshot N times. Two extra ACTIVE types are
     * seeded - the code column is UNIQUE, so a true duplicate row is impossible;
     * a "duplicate type" is a second type with no content of its own - and one
     * generation must produce exactly ONE primary row whose type code is the
     * first active type (the PRIMARY type/code kept for storage compat), while
     * exactly one report version (one snapshot hash) exists.
     */
    @Test
    void duplicateDocumentTypesRenderIdenticalContentFromOneSnapshot() throws Exception {
        String suffix = jobId.substring(0, 8).toUpperCase();
        seedDocumentType("R0DUP" + suffix + "A", 900);
        seedDocumentType("R0DUP" + suffix + "B", 901);
        prepareSubmission();
        inspections.complete(
                technician,
                jobId,
                new com.truereport.technician.api.TechnicianDtos.CompleteRequest(1L),
                null);
        var row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        admin.approve(
                workshopAdmin,
                jobId,
                new com.truereport.jobs.api.WorkshopJobDtos.ApproveJobRequest(
                        null, null, row.version()),
                null);
        row = jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow();
        var version = jobs.latestReportVersion(jobId).orElseThrow();
        int activeTypes = jobs.activeDocumentTypes().size();
        String primaryCode = jobs.activeDocumentTypes().getFirst().code();
        assertTrue(activeTypes >= 2, "the seeded duplicate types plus the platform set");
        publicEvidence.prepare(jobId);

        double readyBefore =
                meters.counter("truereport.report.generation", "status", "ready").count();
        double generatedBefore =
                meters.counter(
                                "truereport.report.generation.documents",
                                "documents",
                                "1")
                        .count();
        documents.generateForVersion(row, version.id());

        assertEquals(
                readyBefore + 1,
                meters.counter("truereport.report.generation", "status", "ready").count(),
                0.0,
                "ONE generation happens, not one per document type");
        assertEquals(
                generatedBefore + 1,
                meters.counter(
                                "truereport.report.generation.documents",
                                "documents",
                                "1")
                        .count(),
                0.0,
                "the snapshot counter records the single generated document");

        var generated = jobs.documents(version.id());
        assertEquals(1, generated.size(), "exactly one primary document per snapshot");
        var primary = generated.getFirst();
        assertEquals(primaryCode, primary.documentTypeCode(),
                "the PRIMARY type/code is preserved on the row");
        assertEquals("READY", primary.status(), String.valueOf(primary.error()));
        assertTrue(
                generated.stream().noneMatch(doc -> doc.documentTypeCode().startsWith("R0DUP")),
                "the extra active types are never rendered");
        String contentHash = contentHash(primary.storageKey());

        // Regenerating the same version+language keeps the same row and bytes:
        // the extra types cannot change the content hash.
        documents.generateForVersion(row, version.id());
        var regenerated = jobs.documents(version.id());
        assertEquals(1, regenerated.size(), "regeneration never inserts a duplicate row");
        assertEquals(primary.id(), regenerated.getFirst().id(), "the same primary row");
        assertEquals(contentHash, contentHash(regenerated.getFirst().storageKey()),
                "duplicate document types must render identical content for one snapshot");

        assertEquals(
                1,
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM platform_report_versions WHERE job_id = ?",
                        Integer.class,
                        jobId),
                "generation must not create a snapshot per type");
        assertEquals(
                version.snapshotHash(),
                jdbc.queryForObject(
                        "SELECT snapshot_hash FROM platform_report_versions WHERE id = ?",
                        String.class,
                        version.id()),
                "the pinned snapshot hash is unchanged");
    }

    /**
     * R2-01: DOCUMENT evidence follows the publication pass but stays
     * workshop-visible only - Q135 keeps the customer view hidden until R2-02
     * adds per-document sharing, so no public copy or derivative exists. The
     * workshop review listing and content endpoint still serve it, tenant-scoped,
     * and a document whose object is missing never blocks publication.
     */
    @Test
    void documentEvidenceStaysWorkshopVisibleAndOutOfThePublicReport() {
        prepareSubmission();
        List<String> documents = jdbc.queryForList(
                "SELECT id FROM platform_evidence_assets WHERE job_id=? AND type='DOCUMENT' ORDER BY captured_at, id",
                String.class, jobId);
        assertFalse(documents.isEmpty(), "the fixture attaches DOCUMENT evidence");
        String documentId = documents.getFirst();
        String itemCode = jdbc.queryForObject(
                "SELECT item_code FROM platform_evidence_assets WHERE id=?",
                String.class, documentId);

        // A document whose object is missing must not block publication (§5).
        String orphan = UUID.randomUUID().toString();
        jdbc.update(
                """
                INSERT INTO platform_evidence_assets
                (id, job_id, item_version_id, item_code, type, status, storage_key, mime, bytes,
                 sha256, captured_at, capture_source, quality_status, created_at, updated_at)
                VALUES (?, ?, ?, 'TEST', 'DOCUMENT', 'VERIFIED', ?, 'application/pdf', 5, ?,
                        UTC_TIMESTAMP(6), 'FILE', 'PENDING', UTC_TIMESTAMP(6), UTC_TIMESTAMP(6))
                """,
                orphan, jobId, itemId, "test/missing-" + orphan, "b".repeat(64));

        publicEvidence.prepare(jobId);

        for (String id : documents) {
            assertEquals(
                    0,
                    jdbc.queryForObject(
                            "SELECT COUNT(*) FROM platform_evidence_assets WHERE id=? AND normalized_key IS NOT NULL",
                            Integer.class,
                            id),
                    "documents never get a public copy");
        }
        var publicRows = reader.publicEvidence(jobId, UUID.randomUUID(), UUID.randomUUID());
        assertFalse(publicRows.isEmpty(), "photos still publish");
        assertTrue(
                publicRows.stream()
                        .noneMatch(row -> documents.contains(row.getEvidenceAssetId().toString())
                                || orphan.equals(row.getEvidenceAssetId().toString())),
                "no document enters the public report evidence set");

        var review = admin.review(workshopAdmin, jobId);
        var listed = review.findings().stream()
                .flatMap(finding -> finding.evidence().stream())
                .filter(evidence -> evidence.id().equals(documentId))
                .findFirst().orElseThrow();
        assertEquals("DOCUMENT", listed.type());
        assertEquals("image/jpeg", listed.mime());
        assertEquals("/api/v1/workshop/jobs/" + jobId + "/evidence/" + documentId + "/content",
                listed.contentUrl());
        // The result projection carries the document count (V106 column).
        evidence.insertResult(jobId, itemId, itemCode, null, "NO_ISSUE_OBSERVED", 100, 100,
                1, 1, 2, false, null);
        assertEquals(
                2,
                admin.review(workshopAdmin, jobId).findings().stream()
                        .filter(finding -> itemCode.equals(finding.stableCode()))
                        .findFirst().orElseThrow().evidenceDocuments(),
                "the listing DTO counts documents");

        var content = admin.reviewEvidenceContent(workshopAdmin, jobId, documentId);
        assertEquals("image/jpeg", content.mime());
        assertArrayEquals(new byte[]{1}, content.bytes());

        var foreign = new CurrentUser(UUID.randomUUID(), "intruder@test", "WORKSHOP_ADMIN",
                UUID.randomUUID(), null);
        assertEquals(
                "JOB_NOT_FOUND",
                assertThrows(
                        ApiException.class,
                        () -> admin.reviewEvidenceContent(foreign, jobId, documentId)).code());
    }

    /**
     * R2-02: the customer sharing flag is per DOCUMENT evidence, hidden by
     * default (Q135), persisted by the workshop toggle and audited; the
     * workshop review listing keeps serving the same evidence/content URL while
     * exposing the sharing state, and the public document listing follows it.
     */
    @Test
    void documentCustomerSharingIsHiddenByDefaultPersistsAndIsTenantScoped() {
        prepareSubmission();
        String documentId = jdbc.queryForObject(
                "SELECT id FROM platform_evidence_assets WHERE job_id=? AND type='DOCUMENT' ORDER BY captured_at, id LIMIT 1",
                String.class, jobId);
        assertNotNull(documentId);

        assertEquals(Boolean.FALSE, jdbc.queryForObject(
                        "SELECT customer_visible FROM platform_evidence_assets WHERE id=?",
                        Boolean.class, documentId),
                "Q135: documents start hidden");
        assertTrue(reader.publicDocuments(jobId).isEmpty(),
                "no document reaches the customer list until shared");

        // The workshop listing is unchanged and now carries the sharing state.
        var listed = admin.review(workshopAdmin, jobId).findings().stream()
                .flatMap(finding -> finding.evidence().stream())
                .filter(evidence -> evidence.id().equals(documentId))
                .findFirst().orElseThrow();
        assertEquals("DOCUMENT", listed.type());
        assertEquals("/api/v1/workshop/jobs/" + jobId + "/evidence/" + documentId + "/content",
                listed.contentUrl());
        assertEquals(Boolean.FALSE, listed.customerVisible());
        assertEquals("image/jpeg", admin.reviewEvidenceContent(
                workshopAdmin, jobId, documentId).mime(),
                "authorized workshop content is unchanged");

        var shared = admin.setEvidenceCustomerVisibility(workshopAdmin, jobId, documentId,
                new com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest(true));
        assertEquals(Boolean.TRUE, shared.customerVisible());
        assertEquals(Boolean.TRUE, jdbc.queryForObject(
                "SELECT customer_visible FROM platform_evidence_assets WHERE id=?",
                Boolean.class, documentId), "the toggle persists");
        assertEquals(1, reader.publicDocuments(jobId).size(),
                "only the shared document is listed");
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_audit_events WHERE action_code=? AND entity_id=?",
                Integer.class, "EVIDENCE_CUSTOMER_VISIBILITY_CHANGED", jobId),
                "the sharing change is audited");

        var hidden = admin.setEvidenceCustomerVisibility(workshopAdmin, jobId, documentId,
                new com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest(false));
        assertEquals(Boolean.FALSE, hidden.customerVisible());
        assertTrue(reader.publicDocuments(jobId).isEmpty(), "hiding takes effect immediately");

        var missingFlag = new com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest(null);
        assertEquals("CUSTOMER_VISIBILITY_REQUIRED",
                assertThrows(ApiException.class, () -> admin.setEvidenceCustomerVisibility(
                        workshopAdmin, jobId, documentId, missingFlag)).code());

        // Tenant scope: a foreign workshop admin never sees or toggles this job.
        var foreign = new CurrentUser(UUID.randomUUID(), "intruder@test", "WORKSHOP_ADMIN",
                UUID.randomUUID(), null);
        assertEquals("JOB_NOT_FOUND",
                assertThrows(ApiException.class, () -> admin.setEvidenceCustomerVisibility(
                        foreign, jobId, documentId,
                        new com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest(true)))
                        .code());

        // Only DOCUMENT evidence is shareable through this control.
        String photoId = jdbc.queryForObject(
                "SELECT id FROM platform_evidence_assets WHERE job_id=? AND type='PHOTO' LIMIT 1",
                String.class, jobId);
        assertEquals("EVIDENCE_NOT_FOUND",
                assertThrows(ApiException.class, () -> admin.setEvidenceCustomerVisibility(
                        workshopAdmin, jobId, photoId,
                        new com.truereport.jobs.api.WorkshopJobDtos.EvidenceVisibilityRequest(true)))
                        .code());
    }

    private String contentHash(String storageKey) throws Exception {
        byte[] stored = storage.get(storageKey);
        return java.util.HexFormat.of()
                .formatHex(java.security.MessageDigest.getInstance("SHA-256").digest(stored));
    }

    void seedDocumentType(String code, int sortOrder) {
        jdbc.update(
                """
                INSERT INTO platform_document_types
                    (id, code, name, status, is_required, sort_order,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, 'ACTIVE', FALSE, ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                """,
                UUID.randomUUID().toString(),
                code,
                "R0 fixture " + code,
                sortOrder);
    }

    @Test
    void bookingIntervalsAreHalfOpenAndTenantScoped() {
        var start = java.time.LocalDateTime.now().plusDays(3).withNano(0);
        jdbc.update(
                "UPDATE platform_jobs SET scheduled_at=?, duration_minutes=60 WHERE id=?",
                start,
                jobId);
        assertTrue(
                jobs.hasScheduleConflict(
                        workshopAdmin.workshopId().toString(),
                        technician.userId().toString(),
                        "other",
                        start.plusMinutes(30),
                        60));
        assertTrue(
                jobs.hasScheduleConflict(
                        workshopAdmin.workshopId().toString(),
                        technician.userId().toString(),
                        "other",
                        start.minusMinutes(30),
                        60));
        assertFalse(
                jobs.hasScheduleConflict(
                        workshopAdmin.workshopId().toString(),
                        technician.userId().toString(),
                        "other",
                        start.plusMinutes(60),
                        60));
        assertFalse(
                jobs.hasScheduleConflict(
                        workshopAdmin.workshopId().toString(),
                        technician.userId().toString(),
                        "other",
                        start.minusMinutes(60),
                        60));
        assertFalse(
                jobs.hasScheduleConflict(
                        workshopAdmin.workshopId().toString(),
                        technician.userId().toString(),
                        jobId,
                        start,
                        60));
        assertFalse(
                jobs.hasScheduleConflict(
                        UUID.randomUUID().toString(),
                        technician.userId().toString(),
                        "other",
                        start,
                        60));
    }

    @Test
    void tamperedReportSnapshotIsNeverExposedThroughAnActiveToken() {
        String version = version();
        link(version, "tamper-token");
        jdbc.update(
                "UPDATE platform_jobs SET status='PUBLISHED', publication_status='PUBLISHED', review_status='APPROVED', consent_granted=TRUE WHERE id=?",
                jobId);
        assertTrue(reader.findByToken("tamper-token").isPresent());
        jdbc.update("UPDATE platform_report_versions SET snapshot_json='[]' WHERE id=?", version);
        assertTrue(reader.findByToken("tamper-token").isEmpty());
    }

    @Test
    void closureRequiresRecordedReceiptAndRetainsPublicationRevocationControls() {
        String version = version();
        link(version, "closed-link");
        jdbc.update(
                "UPDATE platform_jobs SET status='PUBLISHED',publication_status='PUBLISHED',review_status='APPROVED',consent_granted=TRUE WHERE id=?",
                jobId);
        assertEquals(
                "ACKNOWLEDGEMENT_REQUIRED",
                assertThrows(
                                ApiException.class,
                                () ->
                                        admin.close(
                                                workshopAdmin,
                                                jobId,
                                                new com.truereport.jobs.api.WorkshopJobDtos
                                                        .RejectJobRequest("Close", 0)))
                        .code());
        var acknowledged =
                admin.acknowledge(
                        workshopAdmin,
                        jobId,
                        new com.truereport.jobs.api.WorkshopJobDtos.RejectJobRequest(
                                "Customer confirmed receipt in person", 0));
        assertNotNull(acknowledged.acknowledgedAt());
        var closed =
                admin.close(
                        workshopAdmin,
                        jobId,
                        new com.truereport.jobs.api.WorkshopJobDtos.RejectJobRequest(
                                "Inspection delivered", acknowledged.version()));
        assertEquals("CLOSED", closed.status());
        assertNotNull(closed.closedAt());
        assertTrue(
                closed.allowedActions().stream()
                        .noneMatch(action ->
                                java.util.Set.of("EDIT", "ASSIGN", "CANCEL", "APPROVE")
                                        .contains(action.code())));
        assertEquals("ACTIVE", reader.findByToken("closed-link").orElseThrow().status());
        admin.revoke(workshopAdmin, jobId, "PRIVACY");
        assertEquals(
                "CLOSED",
                jobs.findJob(workshopAdmin.workshopId().toString(), jobId).orElseThrow().status());
        assertEquals("REVOKED", reader.findByToken("closed-link").orElseThrow().status());
        assertTrue(
                admin.history(workshopAdmin, jobId, 0, 20).getFirst().occurredAt().endsWith("Z"));
    }
}
