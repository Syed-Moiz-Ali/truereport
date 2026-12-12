package com.truereport.identity;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Persists login-failure counters in an independent transaction.
 *
 * <p>Callers record the failure and then throw {@link com.truereport.shared.error.ApiException}
 * (an unchecked exception) to return 401. Without an independent transaction the
 * surrounding {@code @Transactional} rolls back on that throw and the counter
 * never advances, so the account never locks. Every method here commits on its
 * own before the caller raises.
 */
@Service
public class LoginFailureRecorder {

    private final UserRepository users;

    public LoginFailureRecorder(UserRepository users) {
        this.users = users;
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void recordPasswordFailure(UUID userId, LocalDateTime now) {
        User user = users.findById(userId).orElse(null);
        if (user == null) {
            return;
        }
        user.recordLoginFailure(now);
        users.save(user);
    }

    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void recordTotpFailure(UUID userId, LocalDateTime now) {
        User user = users.findById(userId).orElse(null);
        if (user == null) {
            return;
        }
        user.recordTotpFailure(now);
        users.save(user);
    }
}
