package com.truereport.identity;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.mail.MailService;
import com.truereport.shared.ratelimit.RateLimitStore;
import com.truereport.tenancy.OrganisationService;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.HttpStatus;

import java.time.Duration;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * M7-01/M7 §M: public signup is dark by default - every step answers 404
 * while SIGNUP_ENABLED is off, before touching any dependency.
 */
class SignupServiceGateTest {

    private SignupService service(boolean enabled) {
        return new SignupService(
                Mockito.mock(SignupVerificationRepository.class),
                Mockito.mock(UserRepository.class),
                Mockito.mock(OrganisationService.class),
                Mockito.mock(AuthService.class),
                Mockito.mock(MailService.class),
                Mockito.mock(RateLimitStore.class),
                new SimpleMeterRegistry(),
                Mockito.mock(FieldAuditService.class),
                Mockito.mock(SignupCaptchaVerifier.class),
                Mockito.mock(DisposableEmailDomains.class),
                Mockito.mock(org.springframework.transaction.support.TransactionTemplate.class),
                "http://localhost:8090",
                enabled,
                Duration.ofHours(24),
                3);
    }

    @Test
    void disabledSignupAnswers404OnEveryStep() {
        SignupService service = service(false);

        ApiException request = assertThrows(ApiException.class,
                () -> service.requestVerification("someone@truereport.test", null, null));
        assertEquals(HttpStatus.NOT_FOUND, request.status());

        ApiException verify = assertThrows(ApiException.class,
                () -> service.verify("some-token"));
        assertEquals(HttpStatus.NOT_FOUND, verify.status());

        ApiException complete = assertThrows(ApiException.class,
                () -> service.complete("some-token", "Org", "Branch", "Owner",
                        "Password#12345", null));
        assertEquals(HttpStatus.NOT_FOUND, complete.status());
    }
}
