package com.truereport.dev;

import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.identity.UserStatus;
import com.truereport.tenancy.Organisation;
import com.truereport.tenancy.OrganisationRepository;
import com.truereport.tenancy.Workshop;
import com.truereport.tenancy.WorkshopMembership;
import com.truereport.tenancy.WorkshopMembershipRepository;
import com.truereport.tenancy.WorkshopRepository;
import com.truereport.tenancy.WorkshopRole;
import db.migration.V163__Org_backfill;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

@Component
@Profile("dev")
public class DevDataInitializer implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(DevDataInitializer.class);

    private final boolean enabled;
    private final String seedPassword;
    private final WorkshopRepository workshops;
    private final UserRepository users;
    private final WorkshopMembershipRepository memberships;
    private final OrganisationRepository organisations;
    private final PasswordEncoder passwordEncoder;

    public DevDataInitializer(@Value("${truereport.dev.seed-enabled:false}") boolean enabled,
                              @Value("${truereport.dev.seed-password:}") String seedPassword,
                              WorkshopRepository workshops,
                              UserRepository users,
                              WorkshopMembershipRepository memberships,
                              OrganisationRepository organisations,
                              PasswordEncoder passwordEncoder) {
        this.enabled = enabled;
        this.seedPassword = seedPassword;
        this.workshops = workshops;
        this.users = users;
        this.memberships = memberships;
        this.organisations = organisations;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (!enabled) {
            return;
        }
        if (seedPassword == null || seedPassword.isBlank()) {
            log.warn("DEV_SEED_ENABLED is true but DEV_SEED_PASSWORD is empty; no development users were created.");
            return;
        }
        if (users.findByEmailNormalized("admin.a@truereport.test").isPresent()
                && users.findByEmailNormalized("tech.a@truereport.test").isPresent()
                && users.findByEmailNormalized("admin.b@truereport.test").isPresent()
                && users.findByEmailNormalized("platform@truereport.test").isPresent()
                && users.findByEmailNormalized("platform.b@truereport.test").isPresent()) {
            return;
        }

        Workshop workshopA = findOrCreateWorkshop("Workshop A");
        Workshop workshopB = findOrCreateWorkshop("Workshop B");

        User adminA = findOrCreateUser("admin.a@truereport.test", "Workshop Admin A");
        User techA = findOrCreateUser("tech.a@truereport.test", "Technician A");
        User adminB = findOrCreateUser("admin.b@truereport.test", "Workshop Admin B");
        User platform = findOrCreateUser("platform@truereport.test", "Platform Admin");
        if (!platform.isPlatformAdmin()) {
            platform.setPlatformAdmin(true);
            users.save(platform);
        }
        // Second platform admin (FIX.2/D-FF-02): maker-checker template
        // approval needs a distinct approver; this makes it demonstrable
        // locally without first using the invite UI.
        User platformB = findOrCreateUser("platform.b@truereport.test", "Platform Admin B");
        if (!platformB.isPlatformAdmin()) {
            platformB.setPlatformAdmin(true);
            users.save(platformB);
        }

        assign(workshopA.getId(), adminA.getId(), WorkshopRole.WORKSHOP_ADMIN);
        assign(workshopA.getId(), techA.getId(), WorkshopRole.TECHNICIAN);
        assign(workshopB.getId(), adminB.getId(), WorkshopRole.WORKSHOP_ADMIN);

        log.info("Development seed ensured: admin.a@truereport.test, tech.a@truereport.test, admin.b@truereport.test, platform@truereport.test, platform.b@truereport.test");
        log.info("Development seed password was read from DEV_SEED_PASSWORD and is not logged.");
    }

    private Workshop findOrCreateWorkshop(String name) {
        return workshops.findAllByOrderByNameAsc().stream()
                .filter(w -> name.equals(w.getName()))
                .findFirst()
                .orElseGet(() -> {
                    // M1-04b: workshops.organisation_id is NOT NULL post-V164.
                    String base = V163__Org_backfill.slugify(name);
                    String slug = base;
                    int suffix = 2;
                    while (organisations.existsBySlug(slug)) {
                        String suf = "-" + suffix++;
                        int maxBase = 120 - suf.length();
                        String b = base.length() > maxBase
                                ? base.substring(0, maxBase).replaceAll("-+$", "")
                                : base;
                        slug = b + suf;
                    }
                    Organisation organisation = organisations.save(new Organisation(name, slug));
                    Workshop workshop = new Workshop(name);
                    workshop.setOrganisationId(organisation.getId());
                    return workshops.save(workshop);
                });
    }

    private User findOrCreateUser(String email, String displayName) {
        return users.findByEmailNormalized(email).orElseGet(() -> createUser(email, displayName));
    }

    private void assign(java.util.UUID workshopId, java.util.UUID userId, WorkshopRole role) {
        if (memberships.findByWorkshopIdAndUserId(workshopId, userId).isEmpty()) {
            memberships.save(new WorkshopMembership(workshopId, userId, role, true));
        }
    }

    private User createUser(String email, String displayName) {
        User user = new User(email, passwordEncoder.encode(seedPassword), displayName);
        user.setStatus(UserStatus.ACTIVE);
        return users.save(user);
    }
}
