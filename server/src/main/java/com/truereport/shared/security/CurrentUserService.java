package com.truereport.shared.security;

import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.identity.RefreshTokenRepository;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.shared.error.ApiException;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.UUID;

@Service
public class CurrentUserService {
    private final UserRepository users;
    private final WorkshopMembershipRepository memberships;
    private final WorkshopRepository workshops;
    private final RefreshTokenRepository sessions;
    private final JwtProperties properties;

    public CurrentUserService(
            UserRepository users,
            WorkshopMembershipRepository memberships,
            WorkshopRepository workshops,
            RefreshTokenRepository sessions,
            JwtProperties properties) {
        this.users = users;
        this.memberships = memberships;
        this.workshops = workshops;
        this.sessions = sessions;
        this.properties = properties;
    }

    @Transactional(readOnly = true)
    public CurrentUser require(JwtAuthenticationToken authentication) {
        var jwt = authentication.getToken();
        if (!"access".equals(jwt.getClaimAsString("purpose"))
                || !jwt.getAudience().contains(properties.audience())) throw invalid();
        try {
            UUID userId = UUID.fromString(jwt.getClaimAsString("uid"));
            String role = jwt.getClaimAsString("role");
            String wid = jwt.getClaimAsString("wid");
            UUID workshopId = wid == null ? null : UUID.fromString(wid);
            UUID sessionId = UUID.fromString(jwt.getClaimAsString("sid"));
            var user =
                    users.findById(userId)
                            .filter(value -> value.getStatus() == UserStatus.ACTIVE)
                            .orElseThrow(CurrentUserService::invalid);
            sessions.findById(sessionId)
                    .filter(value ->
                            value.getUserId().equals(userId)
                                    && value.isActive(
                                            java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)))
                    .orElseThrow(CurrentUserService::invalid);
            if ("PLATFORM_ADMIN".equals(role)) {
                if (!user.isPlatformAdmin() || workshopId != null) throw invalid();
            } else {
                if (workshopId == null) throw invalid();
                memberships
                        .findByWorkshopIdAndUserId(workshopId, userId)
                        .filter(value ->
                                "ACTIVE".equals(value.getStatus())
                                        && value.getRole().name().equals(role))
                        .orElseThrow(CurrentUserService::invalid);
                workshops
                        .findById(workshopId)
                        .filter(value -> "ACTIVE".equals(value.getStatus()))
                        .orElseThrow(CurrentUserService::invalid);
            }
            return new CurrentUser(userId, jwt.getSubject(), role, workshopId, sessionId);
        } catch (IllegalArgumentException | NullPointerException exception) {
            throw invalid();
        }
    }

    private static ApiException invalid() {
        return ApiException.unauthorized(
                "AUTH_SESSION_INACTIVE", "This session or workshop access is no longer active");
    }
}
