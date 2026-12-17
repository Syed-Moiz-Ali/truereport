package com.truereport.push;

import com.truereport.billing.EntitlementService;
import com.truereport.identity.UserRepository;
import com.truereport.shared.security.SecretCipher;
import com.truereport.tenancy.WorkshopRepository;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.reset;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * M5-07 send fan-out (M5-enterprise §C.4/§G.7/§L): a notification goes to ALL
 * active tokens of the recipient - never another user's, never an inactive
 * row - an UNREGISTERED provider answer deactivates only that token, and the
 * plan's {@code push_enabled} switch stops the send before any provider call.
 * The provider is a Mockito bean so no network is involved.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.billing.enforcement.enabled=true",
        "truereport.delivery.worker-enabled=false",
        "truereport.webhook.worker-enabled=false",
})
class PushSenderIntegrationTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private PushSender pushSender;
    @Autowired
    private DeviceTokenRepository deviceTokens;
    @Autowired
    private SecretCipher cipher;
    @Autowired
    private UserRepository users;
    @Autowired
    private WorkshopRepository workshops;
    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private EntitlementService entitlements;

    @MockitoBean
    private PushProvider provider;

    private UUID technicianId;
    private UUID adminId;
    private UUID workshopId;
    private UUID organisationId;
    private Boolean originalPushEnabled;

    @BeforeEach
    void setUp() {
        technicianId = users.findByEmailNormalized("tech.a@truereport.test").orElseThrow().getId();
        adminId = users.findByEmailNormalized("admin.a@truereport.test").orElseThrow().getId();
        workshopId = workshops.findAll().stream()
                .filter(workshop -> "Workshop A".equals(workshop.getName()))
                .findFirst().orElseThrow().getId();
        organisationId = workshops.findById(workshopId).orElseThrow().getOrganisationId();
        originalPushEnabled = jdbc.queryForObject(
                "SELECT p.push_enabled FROM plans p JOIN subscriptions s ON s.plan_id = p.id"
                        + " WHERE s.organisation_id = UNHEX(REPLACE(?, '-', ''))",
                Boolean.class, organisationId.toString());
        // The suite shares one dev database: force the push feature ON so a
        // previous run's leftover value can never gate these sends. The plan
        // test flips it off explicitly and @AfterEach restores the original.
        setPushEnabled(true);
        reset(provider);
        when(provider.send(any())).thenReturn(PushProvider.PushResult.accepted("msg-1"));
    }

    @AfterEach
    void cleanup() {
        setPushEnabled(originalPushEnabled);
        jdbc.update("DELETE FROM device_tokens WHERE user_id IN"
                        + " (UNHEX(REPLACE(?, '-', '')), UNHEX(REPLACE(?, '-', '')))",
                technicianId.toString(), adminId.toString());
    }

    private void setPushEnabled(boolean enabled) {
        jdbc.update("UPDATE plans SET push_enabled = ? WHERE id = (SELECT plan_id"
                        + " FROM subscriptions WHERE organisation_id = UNHEX(REPLACE(?, '-', '')))",
                enabled, organisationId.toString());
    }

    private DeviceToken token(UUID userId, String raw, String platform, boolean active) {
        DeviceToken token = new DeviceToken(userId, organisationId,
                DeviceToken.APP_CLIENT_TECHNICIAN, platform, cipher.encrypt(raw),
                DeviceTokenService.sha256(raw), LocalDateTime.now(ZoneOffset.UTC));
        if (!active) {
            token.deactivate(LocalDateTime.now(ZoneOffset.UTC));
        }
        return deviceTokens.save(token);
    }

    private List<PushProvider.PushMessage> sent() {
        ArgumentCaptor<PushProvider.PushMessage> captor =
                ArgumentCaptor.forClass(PushProvider.PushMessage.class);
        verify(provider, org.mockito.Mockito.atLeast(0)).send(captor.capture());
        return captor.getAllValues();
    }

    private Set<String> sentTokens() {
        return sent().stream().map(PushProvider.PushMessage::token)
                .collect(Collectors.toSet());
    }

    @Test
    void sendsToEveryActiveTokenOfTheUserAndNoOneElse() {
        token(technicianId, "tech-token-a-" + RUN, "ANDROID", true);
        token(technicianId, "tech-token-b-" + RUN, "IOS", true);
        token(technicianId, "tech-token-old-" + RUN, "ANDROID", false);
        token(adminId, "admin-token-" + RUN, "ANDROID", true);

        pushSender.sendToUser(technicianId, workshopId, "JOB_ASSIGNED",
                Map.of("jobId", "j-1", "reference", "JOB-1"));

        verify(provider, times(2)).send(any());
        assertEquals(Set.of("tech-token-a-" + RUN, "tech-token-b-" + RUN), sentTokens());
        PushProvider.PushMessage message = sent().get(0);
        assertEquals("TrueReport", message.title());
        assertEquals("New job assignment: JOB-1", message.body());
        assertEquals("JOB_ASSIGNED", message.data().get("type"));
        assertEquals("JOB-1", message.data().get("reference"));
    }

    @Test
    void anUnregisteredAnswerDeactivatesOnlyThatToken() {
        DeviceToken dead = token(technicianId, "dead-token-" + RUN, "ANDROID", true);
        DeviceToken live = token(technicianId, "live-token-" + RUN, "IOS", true);
        when(provider.send(any())).thenAnswer(invocation -> {
            PushProvider.PushMessage message = invocation.getArgument(0);
            return message.token().equals("dead-token-" + RUN)
                    ? PushProvider.PushResult.invalidToken("PUSH_TOKEN_INVALID", "unregistered")
                    : PushProvider.PushResult.accepted("msg-2");
        });

        pushSender.sendToUser(technicianId, workshopId, "JOB_COMPLETED",
                Map.of("jobId", "j-2", "reference", "JOB-2"));

        verify(provider, times(2)).send(any());
        assertFalse(deviceTokens.findById(dead.getId()).orElseThrow().isActive());
        assertTrue(deviceTokens.findById(live.getId()).orElseThrow().isActive());
    }

    @Test
    void aProviderFailureLeavesTheTokenActive() {
        DeviceToken row = token(technicianId, "flaky-token-" + RUN, "ANDROID", true);
        when(provider.send(any())).thenReturn(PushProvider.PushResult.failed(
                "PUSH_UNAVAILABLE", "gateway down"));

        pushSender.sendToUser(technicianId, workshopId, "JOB_APPROVED",
                Map.of("jobId", "j-3", "reference", "JOB-3"));

        verify(provider, times(1)).send(any());
        assertTrue(deviceTokens.findById(row.getId()).orElseThrow().isActive());
    }

    @Test
    void thePlanPushFeatureStopsTheSendBeforeAnyProviderCall() {
        token(technicianId, "gated-token-" + RUN, "ANDROID", true);
        setPushEnabled(false);

        pushSender.sendToUser(technicianId, workshopId, "JOB_ASSIGNED",
                Map.of("jobId", "j-4", "reference", "JOB-4"));

        verify(provider, times(0)).send(any());
        assertEquals(EntitlementService.PUSH_BLOCK_FEATURE,
                entitlements.pushBlockReason(organisationId));
    }
}
